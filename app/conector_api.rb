require 'faraday'
require 'json'
require_relative 'errores'

class ConectorApi
  def initialize(api_url)
    @api_url = api_url
  end

  def registrado?(plataforma, user_id)
    response = Faraday.get("#{@api_url}/usuarios/#{plataforma}/#{user_id}")

    return true if response.status == 200
    return false if response.status == 404

    raise ErrorDeApi, "La API respondió HTTP #{response.status} al consultar la cuenta"
  end

  def registrar(telegram_id, email)
    response = Faraday.post("#{@api_url}/usuarios", { telegram_id:, email: }.to_json,
                            'Content-Type' => 'application/json')

    raise CuentaYaRegistradaError if response.status == 409
    raise ErrorDeApi, "La API respondió HTTP #{response.status} al registrar la cuenta" unless response.status == 201
  end

  def novedades_semanales(telegram_id)
    response = Faraday.get("#{@api_url}/novedades/semanales", { telegram_id: })

    JSON.parse(response.body)
  end
end
