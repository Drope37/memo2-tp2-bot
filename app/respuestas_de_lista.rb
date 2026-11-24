require_relative 'mensajes'

module RespuestasDeLista
  def mostrar_lista(bot, message)
    lista = fiu_flix.lista_para_ver(message.chat.id)
    responder(bot, message, Mensajes.lista_para_ver(lista))
  rescue UsuarioNoRegistradoError
    responder(bot, message, Mensajes::MENSAJE_PEDIR_MAIL)
  rescue ErrorDeApi
    responder(bot, message, Mensajes::MENSAJE_ERROR_TECNICO)
  end

  def agregar_por_titulo(bot, message, titulo)
    resultado = fiu_flix.agregar_a_lista_por_titulo(message.chat.id, titulo)
    responder(bot, message, Mensajes.contenidos_agregados(resultado))
  rescue ContenidoYaEnListaError
    responder(bot, message, "#{titulo} ya está en tu lista para ver.")
  rescue ContenidoInexistenteError
    responder(bot, message, "No tenemos \"#{titulo}\" en el catálogo.")
  end
end
