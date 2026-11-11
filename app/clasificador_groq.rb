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
    respuesta = Faraday.post(URL, cuerpo.to_json, 'Content-Type' => 'application/json', 'Authorization' => "Bearer #{@api_key}")
    etiqueta = JSON.parse(respuesta.body).dig('choices', 0, 'message', 'content')
    etiqueta == 'novedades_semanales' ? :novedades_semanales : :otra
  end
end
