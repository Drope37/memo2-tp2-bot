require 'faraday'
require 'json'

class TraductorGroq
  def initialize(url:, api_key:, modelo:)
    @url = url
    @api_key = api_key
    @modelo = modelo
  end

  def traducir(texto)
    cuerpo = { model: @modelo, messages: [{ role: 'user', content: texto }] }
    respuesta = Faraday.post(@url, cuerpo.to_json, 'Content-Type' => 'application/json', 'Authorization' => "Bearer #{@api_key}")
    JSON.parse(respuesta.body).dig('choices', 0, 'message', 'content')
  end
end
