require 'faraday'
require 'json'

class TraductorGroq
  URL = 'https://api.groq.com/openai/v1/chat/completions'.freeze

  def initialize(api_key:, modelo:)
    @api_key = api_key
    @modelo = modelo
  end

  def traducir(texto)
    cuerpo = { model: @modelo, messages: [{ role: 'user', content: texto }] }
    respuesta = Faraday.post(URL, cuerpo.to_json, 'Content-Type' => 'application/json', 'Authorization' => "Bearer #{@api_key}")
    JSON.parse(respuesta.body).dig('choices', 0, 'message', 'content')
  end
end
