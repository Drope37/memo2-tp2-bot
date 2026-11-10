require 'faraday'
require 'semantic_logger'
require_relative 'errores'

class ConectorApi
  def initialize(api_url, logger: SemanticLogger['ConectorApi'])
    @api_url = api_url
    @logger = logger
  end

  def registrado?(plataforma, user_id)
    url = "#{@api_url}/usuarios/#{plataforma}/#{user_id}"
    response = Faraday.get(url)
    @logger.info("GET #{url}: HTTP #{response.status}")

    return true if response.status == 200
    return false if response.status == 404

    raise ErrorDeApi, "La API respondió HTTP #{response.status} al consultar la cuenta"
  end

  def registrar(telegram_id, email)
    url = "#{@api_url}/usuarios"
    response = Faraday.post(url, { telegram_id:, email: }.to_json, 'Content-Type' => 'application/json')
    @logger.info("POST #{url}: HTTP #{response.status}")

    raise MailInvalidoError if response.status == 400
    raise MailYaRegistradoError if mail_ya_registrado?(response)
    raise CuentaYaRegistradaError if response.status == 409
    raise ErrorDeApi, "La API respondió HTTP #{response.status} al registrar la cuenta" unless response.status == 201
  end

  def novedades_semanales(telegram_id)
    response = Faraday.get("#{@api_url}/novedades/semanales", { telegram_id: })
    raise UsuarioNoRegistradoError if response.status == 403

    JSON.parse(response.body)
  end

  private

  def mail_ya_registrado?(response)
    response.status == 409 && JSON.parse(response.body.to_s)['error'] == 'El mail ya está registrado'
  rescue JSON::ParserError
    false
  end
end
