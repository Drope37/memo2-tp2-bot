require 'faraday'
require 'json'

class ClasificadorGroq
  URL = 'https://api.groq.com/openai/v1/chat/completions'.freeze

  def initialize(api_key:, modelo:)
    @api_key = api_key
    @modelo = modelo
  end

  def intencion(texto)
    cuerpo = { model: @modelo, messages: [{ role: 'user', content: texto }] }
    Faraday.post(URL, cuerpo.to_json, 'Content-Type' => 'application/json', 'Authorization' => "Bearer #{@api_key}")
    :novedades_semanales
  end
end
