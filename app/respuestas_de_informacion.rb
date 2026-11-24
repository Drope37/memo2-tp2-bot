require_relative 'conector_api'
require_relative 'traductor_groq'
require_relative 'fiu_flix'
require_relative 'mensajes'

module RespuestasDeInformacion
  def traductor = TraductorGroq.new(url: ENV.fetch('GROQ_URL'), api_key: ENV.fetch('GROQ_API_KEY'), modelo: ENV.fetch('GROQ_MODEL'))

  def fiu_flix_con_traductor = FiuFlix.new(ConectorApi.new(ENV.fetch('API_URL')), traductor:)

  def mostrar_informacion(bot, message, titulo)
    informacion = fiu_flix_con_traductor.informacion_de_contenido(message.chat.id, titulo)
    return mostrar_opciones(bot, message, informacion.opciones) if informacion.is_a?(OpcionesDeContenido)

    mostrar_poster(bot, message, informacion['poster'])
    responder(bot, message, Mensajes.informacion(informacion))
  rescue UsuarioNoRegistradoError
    responder(bot, message, Mensajes::MENSAJE_PEDIR_MAIL)
  rescue ContenidoInexistenteError
    responder(bot, message, Mensajes.no_esta_en_el_catalogo(titulo))
  rescue InformacionNoEncontradaError
    responder(bot, message, "No encontré información sobre \"#{titulo}\".")
  rescue ErrorDeApi
    responder(bot, message, Mensajes::MENSAJE_ERROR_TECNICO)
  end

  def mostrar_opciones(bot, message, opciones, accion = 'info')
    bot.api.send_message(chat_id: message.chat.id, text: Mensajes::MENSAJE_ELEGIR_CONTENIDO, reply_markup: Mensajes.teclado_de_opciones(opciones, accion))
  end

  def mostrar_poster(bot, message, poster)
    bot.api.send_photo(chat_id: message.chat.id, photo: poster) if poster
  rescue Telegram::Bot::Exceptions::ResponseError => e
    SemanticLogger['Routes'].error("No se pudo mandar el póster #{poster}: #{e.message}")
  end
end
