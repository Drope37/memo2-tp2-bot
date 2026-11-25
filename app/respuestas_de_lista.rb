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
    return mostrar_opciones(bot, message, resultado.opciones, 'lista') if resultado.is_a?(OpcionesDeContenido)

    responder(bot, message, Mensajes.contenidos_agregados(resultado))
  rescue ContenidoYaEnListaError
    responder(bot, message, "#{titulo} ya está en tu lista para ver.")
  rescue ContenidoInexistenteError
    responder(bot, message, Mensajes.no_esta_en_el_catalogo(titulo))
  rescue UsuarioNoRegistradoError
    responder(bot, message, Mensajes::MENSAJE_PEDIR_MAIL)
  rescue ErrorDeApi
    responder(bot, message, Mensajes::MENSAJE_ERROR_TECNICO)
  end

  def quitar_por_titulo(bot, message, titulo)
    resultado = fiu_flix.quitar_de_lista_por_titulo(message.chat.id, titulo)
    return mostrar_opciones(bot, message, resultado.opciones, 'quitar') if resultado.is_a?(OpcionesDeContenido)

    responder(bot, message, Mensajes.contenido_quitado(resultado))
  rescue ContenidoNoEstaEnListaError
    responder(bot, message, Mensajes.no_esta_en_tu_lista(titulo))
  rescue UsuarioNoRegistradoError
    responder(bot, message, Mensajes::MENSAJE_PEDIR_MAIL)
  rescue ErrorDeApi
    responder(bot, message, Mensajes::MENSAJE_ERROR_TECNICO)
  end

  def quitar_elegido(bot, callback, imdb_id)
    quitado = fiu_flix.quitar_de_lista_elegido(callback.message.chat.id, imdb_id)
    responder(bot, callback.message, Mensajes.contenido_quitado(quitado))
  ensure
    bot.api.answer_callback_query(callback_query_id: callback.id)
  end

  def agregar_elegidos(bot, callback, imdb_ids)
    resultado = fiu_flix.agregar_a_lista_elegidos(callback.message.chat.id, imdb_ids)
    responder(bot, callback.message, Mensajes.contenidos_agregados(resultado))
  rescue ContenidoYaEnListaError
    responder(bot, callback.message, Mensajes::MENSAJE_CONTENIDO_YA_EN_LA_LISTA)
  rescue ErrorDeApi
    responder(bot, callback.message, Mensajes::MENSAJE_ERROR_TECNICO)
  ensure
    bot.api.answer_callback_query(callback_query_id: callback.id)
  end
end
