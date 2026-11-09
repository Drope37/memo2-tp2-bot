require 'faraday'

class ConectorApi
  def initialize(api_url)
    @api_url = api_url
  end

  def registrado?(plataforma, user_id)
    response = Faraday.get("#{@api_url}/usuarios/#{plataforma}/#{user_id}")

    return true if response.status == 200
    return false if response.status == 404

    raise "Error al consultar el registro: HTTP #{response.status}"
  end

  def registrar(telegram_id, email)
    Faraday.post("#{@api_url}/usuarios", { telegram_id:, email: }.to_json,
                 'Content-Type' => 'application/json')
  end
end
