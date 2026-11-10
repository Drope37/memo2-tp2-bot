require_relative 'errores'

class FiuFlix
  def initialize(conector_api)
    @conector_api = conector_api
  end

  def necesita_mail?(user_id)
    !@conector_api.registrado?('telegram', user_id)
  end

  def registrar(telegram_id, email)
    @conector_api.registrar(telegram_id, email)
    true
  rescue ErrorDeApi
    false
  end

  def novedades_semanales(telegram_id)
    @conector_api.novedades_semanales(telegram_id)
  end
end
