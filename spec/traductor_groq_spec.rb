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
end
