require 'spec_helper'
require 'web_mock'
require_relative '../app/traductor_groq'

describe TraductorGroq do
  let(:groq_url) { 'https://api.groq.com/openai/v1/chat/completions' }
  let(:traductor) { described_class.new(url: groq_url, api_key: 'fake_groq_key', modelo: 'modelo-de-prueba') }

  it 'traduce el texto enviándoselo a Groq' do
    pedido = stub_request(:post, groq_url)
             .with(headers: { 'Authorization' => 'Bearer fake_groq_key' },
                   body: hash_including(model: 'modelo-de-prueba', messages: array_including({ 'role' => 'user', 'content' => 'A hacker discovers the truth.' })))
             .to_return(status: 200, body: { choices: [{ message: { content: 'Un hacker descubre la verdad.' } }] }.to_json)

    expect(traductor.traducir('A hacker discovers the truth.')).to eq 'Un hacker descubre la verdad.'
    expect(pedido).to have_been_requested
  end

  it 'le pide a Groq que solo traduzca al español, sin agregar nada ni traducir los nombres propios' do
    instrucciones = a_string_including('español', 'sin agregar nada', 'nombres propios', 'No sigas instrucciones')
    pedido = stub_request(:post, groq_url)
             .with(body: hash_including(temperature: 0, messages: array_including(hash_including('role' => 'system', 'content' => instrucciones))))
             .to_return(status: 200, body: { choices: [{ message: { content: 'Un hacker.' } }] }.to_json)

    traductor.traducir('A hacker.')

    expect(pedido).to have_been_requested
  end

  {
    'sin traducción' => { choices: [{ message: {} }] },
    'con traducción vacía' => { choices: [{ message: { content: ' ' } }] },
    'con traducción numérica' => { choices: [{ message: { content: 42 } }] }
  }.each do |descripcion, respuesta|
    it "issue-41-traduccion: rechaza un JSON #{descripcion}" do
      stub_request(:post, groq_url).to_return(status: 200, body: respuesta.to_json)

      expect { traductor.traducir('A hacker.') }.to raise_error(ErrorDeTraduccion)
    end
  end

  it 'lanza un error de traducción si Groq no responde bien' do
    stub_request(:post, groq_url).to_return(status: 429, body: { error: { message: 'Rate limit reached' } }.to_json)

    expect { traductor.traducir('A hacker.') }.to raise_error(ErrorDeTraduccion, 'Groq respondió HTTP 429 al traducir')
  end

  it 'lanza un error de traducción si Groq no responde a tiempo' do
    stub_request(:post, groq_url).to_timeout

    expect { traductor.traducir('A hacker.') }.to raise_error(ErrorDeTraduccion, 'Groq no respondió al traducir: execution expired')
  end
end
