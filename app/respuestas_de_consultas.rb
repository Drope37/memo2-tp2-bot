require_relative 'mensajes'

module RespuestasDeConsultas
  def mostrar_novedades(bot, message)
    novedades = fiu_flix.novedades_semanales(message.chat.id)
    responder(bot, message, Mensajes.novedades(novedades))
  rescue UsuarioNoRegistradoError
    responder(bot, message, Mensajes::MENSAJE_PEDIR_MAIL)
  rescue ErrorDeApi
    responder(bot, message, Mensajes::MENSAJE_ERROR_TECNICO)
  end

  def mostrar_recomendacion(bot, message, genero)
    recomendados = fiu_flix.recomendacion(message.chat.id, genero)
    return responder(bot, message, Mensajes.recomendacion(recomendados, genero)) if recomendados.empty?

    bot.api.send_message(chat_id: message.chat.id, text: Mensajes.recomendacion(recomendados, genero), reply_markup: Mensajes.teclado_de_recomendacion(recomendados))
  rescue GeneroNoConfiguradoError
    responder(bot, message, "No tenemos contenido del género #{genero}.")
  rescue UsuarioNoRegistradoError
    responder(bot, message, Mensajes::MENSAJE_PEDIR_MAIL)
  rescue ErrorDeApi
    responder(bot, message, Mensajes::MENSAJE_ERROR_TECNICO)
  end
end
