class FiuFlix
  def initialize(conector_api)
    @conector_api = conector_api
  end

  def necesita_mail?(user_id)
    !@conector_api.registrado?('telegram', user_id)
  end
end
