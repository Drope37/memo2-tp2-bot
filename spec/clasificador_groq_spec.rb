require 'spec_helper'
require 'web_mock'
require_relative '../app/clasificador_groq'

describe ClasificadorGroq do
  let(:groq_url) { 'https://api.groq.com/openai/v1/chat/completions' }
  let(:clasificador) { described_class.new(url: groq_url, api_key: 'fake_groq_key', modelo: 'modelo-de-prueba') }

  it 'configura los límites de espera del clasificador' do
    expect(Faraday).to receive(:new).with(request: { open_timeout: 5, timeout: 5 }).and_call_original

    described_class.new(url: groq_url, api_key: 'fake_groq_key', modelo: 'modelo-de-prueba')
  end

  it 'reconoce un pedido de novedades enviándole a Groq el texto del usuario' do
    pedido = stub_request(:post, groq_url)
             .with(headers: { 'Authorization' => 'Bearer fake_groq_key' },
                   body: hash_including(model: 'modelo-de-prueba', messages: array_including({ 'role' => 'user', 'content' => '¿qué hay de nuevo esta semana?' })))
             .to_return(status: 200, body: { choices: [{ message: { content: 'novedades_semanales' } }] }.to_json)

    expect(clasificador.pedido('¿qué hay de nuevo esta semana?')).to eq Pedido.new(:novedades_semanales)
    expect(pedido).to have_been_requested
  end

  it 'toma como otra cosa cualquier respuesta de Groq que no sea una intención habilitada' do
    stub_request(:post, groq_url)
      .to_return(status: 200, body: { choices: [{ message: { content: 'Sí, hoy llueve a la tarde.' } }] }.to_json)

    expect(clasificador.pedido('¿va a llover hoy?')).to eq Pedido.new(:otra)
  end

  it 'lanza un error técnico si Groq no responde bien' do
    stub_request(:post, groq_url).to_return(status: 429, body: { error: { message: 'Rate limit reached' } }.to_json)

    expect { clasificador.pedido('¿qué hay de nuevo esta semana?') }
      .to raise_error(ErrorDeClasificador, 'Groq respondió HTTP 429 al clasificar el pedido')
  end

  it 'le pide a Groq que responda solo con una de las intenciones habilitadas' do
    pedido = stub_request(:post, groq_url)
             .with(body: hash_including(temperature: 0, messages: array_including(hash_including('role' => 'system', 'content' => a_string_including('novedades_semanales')))))
             .to_return(status: 200, body: { choices: [{ message: { content: 'otra' } }] }.to_json)

    clasificador.pedido('¿va a llover hoy?')

    expect(pedido).to have_been_requested
  end

  it 'loguea cada consulta a Groq con el código de respuesta y la intención' do
    logger = instance_double(SemanticLogger::Logger)
    stub_request(:post, groq_url).to_return(status: 200, body: { choices: [{ message: { content: 'novedades_semanales' } }] }.to_json)

    expect(logger).to receive(:info).with("POST #{groq_url}: HTTP 200")
    expect(logger).to receive(:info).with('Groq respondió "novedades_semanales": intención novedades_semanales')

    described_class.new(url: groq_url, api_key: 'fake_groq_key', modelo: 'modelo-de-prueba', logger:).pedido('¿qué hay de nuevo esta semana?')
  end

  it 'reconoce un pedido de recomendación con el género que nombra el usuario' do
    stub_request(:post, groq_url).to_return(status: 200, body: { choices: [{ message: { content: 'recomendacion|Acción' } }] }.to_json)

    expect(clasificador.pedido('recomendame una de acción')).to eq Pedido.new(:recomendacion, 'Acción')
  end

  it 'reconoce un pedido de recomendación sin género' do
    stub_request(:post, groq_url)
      .to_return(status: 200, body: { choices: [{ message: { content: 'recomendacion' } }] }.to_json)

    expect(clasificador.pedido('recomendame algo')).to eq Pedido.new(:recomendacion)
  end

  it 'le pide a Groq la etiqueta de recomendación si el usuario no nombra un género' do
    instruccion = a_string_including('recomendacion (el usuario pide una recomendación sin nombrar un género)')
    pedido = stub_request(:post, groq_url)
             .with(body: hash_including(messages: array_including(hash_including('role' => 'system', 'content' => instruccion))))
             .to_return(status: 200, body: { choices: [{ message: { content: 'recomendacion' } }] }.to_json)
    clasificador.pedido('¿qué me recomendás?')

    expect(pedido).to have_been_requested
  end

  it 'reconoce un pedido de información con el título que nombra el usuario' do
    stub_request(:post, groq_url).to_return(status: 200, body: { choices: [{ message: { content: 'informacion|Matrix' } }] }.to_json)

    expect(clasificador.pedido('¿de qué se trata Matrix?')).to eq Pedido.new(intencion: :informacion, titulo: 'Matrix')
  end

  it 'toma como otra cosa un pedido de información que no trae el título' do
    stub_request(:post, groq_url).to_return(status: 200, body: { choices: [{ message: { content: 'informacion' } }] }.to_json)

    expect(clasificador.pedido('quiero información')).to eq Pedido.new(:otra)
  end

  it 'le pide a Groq la etiqueta de información con el título tal como lo escribió el usuario' do
    pedido = stub_request(:post, groq_url)
             .with(body: hash_including(messages: array_including(hash_including('role' => 'system', 'content' => a_string_including('informacion|<título>', 'tal como lo escribió')))))
             .to_return(status: 200, body: { choices: [{ message: { content: 'otra' } }] }.to_json)

    clasificador.pedido('¿de qué se trata Matrix?')

    expect(pedido).to have_been_requested
  end

  it 'reconoce un pedido de ver la lista para ver' do
    stub_request(:post, groq_url)
      .to_return(status: 200, body: { choices: [{ message: { content: 'ver_lista' } }] }.to_json)

    expect(clasificador.pedido('mostrame mi lista')).to eq Pedido.new(:ver_lista)
  end

  it 'le pide a Groq la etiqueta de ver la lista si el usuario pide ver su lista' do
    instruccion = a_string_including('ver_lista (el usuario pide ver su lista para ver)')
    pedido = stub_request(:post, groq_url)
             .with(body: hash_including(messages: array_including(hash_including('role' => 'system', 'content' => instruccion))))
             .to_return(status: 200, body: { choices: [{ message: { content: 'ver_lista' } }] }.to_json)
    clasificador.pedido('mostrame mi lista')

    expect(pedido).to have_been_requested
  end

  it 'reconoce un pedido de agregar a la lista para ver con el título que nombra el usuario' do
    stub_request(:post, groq_url)
      .to_return(status: 200, body: { choices: [{ message: { content: 'agregar_a_lista|Dark' } }] }.to_json)

    expect(clasificador.pedido('agregá Dark a mi lista')).to eq Pedido.new(intencion: :agregar_a_lista, titulo: 'Dark')
  end

  it 'le pide a Groq la etiqueta de agregar a la lista con el título que nombra el usuario' do
    instruccion = a_string_including('agregar_a_lista|<título> (el usuario pide agregar una película, serie o miniserie a su lista para ver')
    pedido = stub_request(:post, groq_url)
             .with(body: hash_including(messages: array_including(hash_including('role' => 'system', 'content' => instruccion))))
             .to_return(status: 200, body: { choices: [{ message: { content: 'agregar_a_lista|Dark' } }] }.to_json)
    clasificador.pedido('agregá Dark a mi lista')

    expect(pedido).to have_been_requested
  end

  it 'reconoce un pedido de quitar de la lista para ver con el título que nombra el usuario' do
    stub_request(:post, groq_url)
      .to_return(status: 200, body: { choices: [{ message: { content: 'quitar_de_lista|Matrix' } }] }.to_json)

    expect(clasificador.pedido('sacá Matrix de mi lista')).to eq Pedido.new(intencion: :quitar_de_lista, titulo: 'Matrix')
  end

  it 'le pide a Groq la etiqueta de quitar de la lista con el título que nombra el usuario' do
    instruccion = a_string_including('quitar_de_lista|<título> (el usuario pide sacar o quitar una película, serie o miniserie de su lista para ver; ' \
                                     'copiá el título tal como lo escribió, por ejemplo quitar_de_lista|Matrix)')
    pedido = stub_request(:post, groq_url)
             .with(body: hash_including(messages: array_including(hash_including('role' => 'system', 'content' => instruccion))))
             .to_return(status: 200, body: { choices: [{ message: { content: 'quitar_de_lista|Matrix' } }] }.to_json)
    clasificador.pedido('sacá Matrix de mi lista')

    expect(pedido).to have_been_requested
  end
end
