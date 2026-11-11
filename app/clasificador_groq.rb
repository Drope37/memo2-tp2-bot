require 'faraday'
require 'json'
require 'semantic_logger'
require_relative 'errores'

class ClasificadorGroq
  URL = 'https://api.groq.com/openai/v1/chat/completions'.freeze

  def initialize(api_key:, modelo:, logger: SemanticLogger['ClasificadorGroq'])
    @api_key = api_key
    @modelo = modelo
    @logger = logger
  end

  def intencion(texto)
    cuerpo = { model: @modelo, messages: [{ role: 'user', content: texto }] }
    respuesta = Faraday.post(URL, cuerpo.to_json, 'Content-Type' => 'application/json', 'Authorization' => "Bearer #{@api_key}")
    @logger.info("POST #{URL}: HTTP #{respuesta.status}")
    raise ErrorDeClasificador, "Groq respondió HTTP #{respuesta.status} al clasificar el pedido" unless respuesta.status == 200

    etiqueta = JSON.parse(respuesta.body).dig('choices', 0, 'message', 'content')
    resultado = etiqueta == 'novedades_semanales' ? :novedades_semanales : :otra
    @logger.info("Groq respondió #{etiqueta.inspect}: intención #{resultado}")
    resultado  
  end
end
