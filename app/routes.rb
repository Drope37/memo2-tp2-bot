require "#{File.dirname(__FILE__)}/../lib/routing"
require "#{File.dirname(__FILE__)}/../lib/version"
require_relative 'conector_api'
require_relative 'clasificador_groq'
require_relative 'traductor_groq'
require_relative 'fiu_flix'
require_relative 'mensajes'

class Routes # rubocop:disable Metrics/ClassLength
  include Routing

  def self.fiu_flix = FiuFlix.new(ConectorApi.new(ENV.fetch('API_URL')))

  def self.traductor = TraductorGroq.new(url: ENV.fetch('GROQ_URL'), api_key: ENV.fetch('GROQ_API_KEY'), modelo: ENV.fetch('GROQ_MODEL'))

  def self.fiu_flix_con_traductor = FiuFlix.new(ConectorApi.new(ENV.fetch('API_URL')), traductor:)

  def self.saludar(bot, message, texto_para_registrado)
    texto = fiu_flix.necesita_mail?(message.chat.id) ? Mensajes::MENSAJE_BIENVENIDA : texto_para_registrado
    bot.api.send_message(chat_id: message.chat.id, text: texto)
  rescue ErrorDeApi
    bot.api.send_message(chat_id: message.chat.id, text: Mensajes::MENSAJE_ERROR_TECNICO)
  end

  def self.responder(bot, message, texto) = bot.api.send_message(chat_id: message.chat.id, text: texto)

  def self.pedido_de(message)
    return Pedido.new(:otra) if message.text.nil?

    clasificador = ClasificadorGroq.new(url: ENV.fetch('GROQ_URL'), api_key: ENV.fetch('GROQ_API_KEY'), modelo: ENV.fetch('GROQ_MODEL'))
    FiuFlix.new(ConectorApi.new(ENV.fetch('API_URL')), clasificador:).interpretar(message.text)
  end

  def self.mostrar_novedades(bot, message)
    novedades = fiu_flix.novedades_semanales(message.chat.id)
    responder(bot, message, Mensajes.novedades(novedades))
  rescue UsuarioNoRegistradoError
    responder(bot, message, Mensajes::MENSAJE_PEDIR_MAIL)
  end

  def self.mostrar_recomendacion(bot, message, genero)
    recomendados = fiu_flix.recomendacion(message.chat.id, genero)
    responder(bot, message, Mensajes.recomendacion(recomendados, genero))
  rescue GeneroNoConfiguradoError
    responder(bot, message, "No tenemos contenido del género #{genero}.")
  rescue UsuarioNoRegistradoError
    responder(bot, message, Mensajes::MENSAJE_PEDIR_MAIL)
  rescue ErrorDeApi
    responder(bot, message, Mensajes::MENSAJE_ERROR_TECNICO)
  end

  def self.mostrar_informacion(bot, message, titulo)
    informacion = fiu_flix_con_traductor.informacion_de_contenido(message.chat.id, titulo)
    return mostrar_opciones(bot, message, informacion.opciones) if informacion.is_a?(OpcionesDeContenido)

    mostrar_poster(bot, message, informacion['poster'])
    responder(bot, message, Mensajes.informacion(informacion))
  rescue UsuarioNoRegistradoError
    responder(bot, message, Mensajes::MENSAJE_PEDIR_MAIL)
  rescue ContenidoInexistenteError
    responder(bot, message, "No tenemos \"#{titulo}\" en el catálogo.")
  rescue InformacionNoEncontradaError
    responder(bot, message, "No encontré información sobre \"#{titulo}\".")
  rescue ErrorDeApi
    responder(bot, message, Mensajes::MENSAJE_ERROR_TECNICO)
  end

  def self.mostrar_opciones(bot, message, opciones) = bot.api.send_message(chat_id: message.chat.id, text: Mensajes::MENSAJE_ELEGIR_CONTENIDO, reply_markup: Mensajes.teclado_de_opciones(opciones))

  def self.mostrar_poster(bot, message, poster)
    bot.api.send_photo(chat_id: message.chat.id, photo: poster) if poster
  rescue Telegram::Bot::Exceptions::ResponseError => e
    SemanticLogger['Routes'].error("No se pudo mandar el póster #{poster}: #{e.message}")
  end

  on_message '/start' do |bot, message|
    saludar(bot, message, "Hola, #{message.from.first_name}")
  end

  on_message '/version' do |bot, message|
    bot.api.send_message(chat_id: message.chat.id, text: Version.current)
  end

  default do |bot, message|
    pedido = pedido_de(message)
    case pedido.intencion
    when :novedades_semanales then mostrar_novedades(bot, message)
    when :recomendacion then mostrar_recomendacion(bot, message, pedido.genero)
    when :informacion then mostrar_informacion(bot, message, pedido.titulo)
    else saludar(bot, message, 'Perdón, no puedo responder sobre eso.')
    end
  rescue ErrorDeClasificador
    bot.api.send_message(chat_id: message.chat.id, text: Mensajes::MENSAJE_ERROR_TECNICO)
  end

  on_message_pattern(/\A(?<email>.*@.*)\z/) do |bot, message, args|
    texto = if fiu_flix.registrar(message.chat.id, args['email'])
              "¡Listo! Quedaste registrado con #{args['email']}."
            else
              Mensajes::MENSAJE_ERROR_TECNICO
            end

    bot.api.send_message(chat_id: message.chat.id, text: texto)
  rescue CuentaYaRegistradaError
    bot.api.send_message(chat_id: message.chat.id, text: 'Esta cuenta de Telegram ya está registrada.')
  rescue MailInvalidoError
    bot.api.send_message(chat_id: message.chat.id, text: 'Ese mail no es válido. Revisalo y mandámelo de nuevo.')
  rescue MailYaRegistradoError
    bot.api.send_message(chat_id: message.chat.id, text: 'Ese mail ya está registrado con otra cuenta de Telegram.')
  end

  on_message_pattern(/\Ahola\b/i) do |bot, message, _args|
    saludar(bot, message, "Hola, #{message.from.first_name}")
  end

  on_callback_data_pattern(/\Acalificar:(?<imdb_id>[^:]+):(?<puntaje>[1-5])\z/) do |bot, callback, args|
    calificacion = fiu_flix.calificar(callback.message.chat.id, args['imdb_id'], args['puntaje'].to_i)
    bot.api.send_message(chat_id: callback.message.chat.id, text: "¡Gracias! Registré tu calificación de #{calificacion['titulo']}: #{args['puntaje']}.")
  rescue ContenidoYaCalificadoError
    bot.api.send_message(chat_id: callback.message.chat.id, text: "Ya calificaste #{Mensajes.titulo_de_la_pregunta(callback.message.text)}.")
  rescue ErrorDeApi
    bot.api.send_message(chat_id: callback.message.chat.id, text: Mensajes::MENSAJE_ERROR_TECNICO)
  ensure
    bot.api.answer_callback_query(callback_query_id: callback.id)
  end

  on_callback_data_pattern(/\Ainfo:(?<imdb_id>[^:]+)\z/) do |bot, callback, args|
    informacion = fiu_flix_con_traductor.informacion_de_contenido_elegido(callback.message.chat.id, args['imdb_id'])
    mostrar_poster(bot, callback.message, informacion['poster'])
    responder(bot, callback.message, Mensajes.informacion(informacion))
  ensure
    bot.api.answer_callback_query(callback_query_id: callback.id)
  end

  on_message 'novedades' do |bot, message|
    mostrar_novedades(bot, message)
  end
end
