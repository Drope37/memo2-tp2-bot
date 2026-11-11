require 'spec_helper'
require 'web_mock'
require_relative '../app/clasificador_groq'

describe ClasificadorGroq do
  let(:groq_url) { 'https://api.groq.com/openai/v1/chat/completions' }
  let(:clasificador) { described_class.new(api_key: 'fake_groq_key', modelo: 'modelo-de-prueba') }

  it 'reconoce un pedido de novedades enviándole a Groq el texto del usuario' do
    pedido = stub_request(:post, groq_url)
             .with(headers: { 'Authorization' => 'Bearer fake_groq_key' },
                   body: hash_including(model: 'modelo-de-prueba', messages: array_including({ 'role' => 'user', 'content' => '¿qué hay de nuevo esta semana?' })))
             .to_return(status: 200, body: { choices: [{ message: { content: 'novedades_semanales' } }] }.to_json)

    expect(clasificador.intencion('¿qué hay de nuevo esta semana?')).to eq :novedades_semanales
    expect(pedido).to have_been_requested
  end

  it 'toma como otra cosa cualquier respuesta de Groq que no sea una intención habilitada' do
    stub_request(:post, groq_url)
      .to_return(status: 200, body: { choices: [{ message: { content: 'Sí, hoy llueve a la tarde.' } }] }.to_json)

    expect(clasificador.intencion('¿va a llover hoy?')).to eq :otra
  end

  it 'lanza un error técnico si Groq no responde bien' do
    stub_request(:post, groq_url).to_return(status: 429, body: { error: { message: 'Rate limit reached' } }.to_json)

    expect { clasificador.intencion('¿qué hay de nuevo esta semana?') }
      .to raise_error(ErrorDeClasificador, 'Groq respondió HTTP 429 al clasificar el pedido')
  end
end
