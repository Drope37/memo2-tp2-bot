require_relative 'mensajes'

module RespuestasDeLista
  def mostrar_lista(bot, message)
    lista = fiu_flix.lista_para_ver(message.chat.id)
    responder(bot, message, Mensajes.lista_para_ver(lista))
  rescue UsuarioNoRegistradoError
    responder(bot, message, Mensajes::MENSAJE_PEDIR_MAIL)
  end
end
