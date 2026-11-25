require 'faraday'
require 'semantic_logger'
require_relative 'errores'

class ClienteHttpDeApi
  CABECERA_CORRELATION_ID = 'cid'.freeze
  SEGUNDOS_DE_ESPERA = 5

  def initialize(url_base:, logger:)
    @url_base = url_base
    @logger = logger
    @conexion = Faraday.new(request: { open_timeout: SEGUNDOS_DE_ESPERA, timeout: SEGUNDOS_DE_ESPERA })
  end

  def pedir(metodo, ruta, datos = nil)
    url = "#{@url_base}#{ruta}"
    response = %i[get delete].include?(metodo) ? @conexion.public_send(metodo, url, datos, cabeceras) : @conexion.public_send(metodo, url, datos.to_json, cabeceras)
    @logger.info("#{metodo.upcase} #{url}: HTTP #{response.status}")
    response
  rescue Faraday::Error => e
    raise ErrorDeApi, "La API no respondió a #{metodo.upcase} #{ruta}: #{e.class}"
  end

  private

  def cabeceras
    { 'Content-Type' => 'application/json', CABECERA_CORRELATION_ID => Thread.current[:cid] }.compact
  end
end
