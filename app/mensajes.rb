module Mensajes
  MENSAJE_ERROR_TECNICO = 'Hubo un problema técnico, probá de nuevo más tarde.'.freeze
  MENSAJE_BIENVENIDA = '¡Hola! Soy el bot de FiuFlix 🎬 Para empezar, pasame el mail con el que estás registrado en Netflix.'.freeze
  MENSAJE_PEDIR_MAIL = 'Para usar el bot, primero necesito tu mail. ¿Me lo pasás?'.freeze
  MENSAJE_ELEGIR_CONTENIDO = 'Encontré más de un contenido con ese título. ¿Cuál querés?'.freeze
  MENSAJE_INFORMACION_NO_ENCONTRADA = 'No encontré información sobre ese contenido.'.freeze
  MENSAJE_LISTA_PARA_VER_VACIA = 'Tu lista para ver está vacía.'.freeze
  MENSAJE_CONTENIDO_YA_EN_LA_LISTA = 'Ese contenido ya está en tu lista para ver.'.freeze
  TIPOS_DE_CONTENIDO = { 'pelicula' => 'Película', 'serie' => 'Serie', 'miniserie' => 'Miniserie' }.freeze

  PEDIDOS_DISPONIBLES = <<~TEXTO.chomp.freeze
    • Las novedades de la semana: "¿qué hay de nuevo?"
    • Una recomendación de un género: "recomendame una de acción"
    • Una recomendación sin género: "recomendame algo"
    • Información de un contenido: "¿de qué se trata Gladiador?"
    • Ver tu lista para ver: "mostrame mi lista"
    • Agregar un contenido a tu lista: "agregá Dark a mi lista"
    • Sacar un contenido de tu lista: "sacá Dark de mi lista"

    Y cuando Netflix me avise que terminaste algo, te pregunto qué te pareció.
  TEXTO

  MENSAJE_PEDIDO_NO_ENTENDIDO = "No puedo ayudarte con eso, pero podés pedirme:\n#{PEDIDOS_DISPONIBLES}".freeze

  def self.saludo_con_ayuda(nombre)
    "¡Hola, #{nombre}!\n\nPodés pedirme:\n#{PEDIDOS_DISPONIBLES}"
  end

  def self.lista_de_contenidos(contenidos)
    contenidos.map { |contenido| "- #{contenido['titulo']} (#{contenido['generos'].join(', ')})" }.join("\n")
  end

  def self.lista_numerada_de_contenidos(contenidos)
    contenidos.each_with_index.map { |contenido, posicion| "#{posicion + 1}. #{contenido['titulo']} (#{contenido['generos'].join(', ')})" }.join("\n")
  end

  def self.novedades(novedades)
    return 'No hay novedades esta semana.' if novedades.empty?

    para_mostrar = novedades.map { |novedad| novedad.merge('titulo' => titulo_de_novedad(novedad)) }
    "Novedades de la semana:\n#{lista_de_contenidos(para_mostrar)}"
  end

  def self.titulo_de_novedad(novedad)
    return novedad['titulo'] unless novedad['capitulos_nuevos']
    return "#{novedad['titulo']} - capítulos nuevos" if novedad['temporada'].nil?

    "#{novedad['titulo']} - Temporada #{novedad['temporada']} capítulos nuevos"
  end

  def self.recomendacion(recomendados, genero)
    return "Te recomiendo:\n#{lista_numerada_de_contenidos(recomendados)}" unless recomendados.empty?
    return "Ya viste todo lo que tenemos de #{genero}." unless genero.nil?

    'Todavía no tengo una recomendación para vos. Si querés, preguntame por las novedades de la semana.'
  end

  def self.pregunta_de_calificacion(titulo) = "¿Qué te pareció #{titulo}?"

  def self.teclado_de_calificacion(imdb_id)
    botones = (1..5).map do |puntaje|
      Telegram::Bot::Types::InlineKeyboardButton.new(text: puntaje.to_s, callback_data: "calificar:#{imdb_id}:#{puntaje}")
    end
    Telegram::Bot::Types::InlineKeyboardMarkup.new(inline_keyboard: [botones])
  end

  def self.teclado_de_recomendacion(recomendados)
    agregar_cada_uno = recomendados.each_with_index.map do |contenido, posicion|
      Telegram::Bot::Types::InlineKeyboardButton.new(text: "Agregar #{posicion + 1}", callback_data: "lista:#{contenido['imdb_id']}")
    end
    agregar_todas = Telegram::Bot::Types::InlineKeyboardButton.new(text: 'Agregar todas', callback_data: "lista:#{recomendados.map { |contenido| contenido['imdb_id'] }.join(',')}")
    Telegram::Bot::Types::InlineKeyboardMarkup.new(inline_keyboard: [agregar_cada_uno, [agregar_todas]])
  end

  def self.teclado_de_opciones(opciones, accion = 'info')
    botones = opciones.map do |opcion|
      [Telegram::Bot::Types::InlineKeyboardButton.new(text: contenido_resumido(opcion), callback_data: "#{accion}:#{opcion['imdb_id']}")]
    end
    Telegram::Bot::Types::InlineKeyboardMarkup.new(inline_keyboard: botones)
  end

  def self.lista_para_ver(contenidos)
    return MENSAJE_LISTA_PARA_VER_VACIA if contenidos.empty?

    lineas = contenidos.each_with_index.map { |contenido, posicion| "#{posicion + 1}. #{contenido_resumido(contenido)}" }
    "Tu lista para ver:\n#{lineas.join("\n")}"
  end

  def self.contenidos_agregados(resultado)
    confirmacion = "Agregué #{titulos(resultado['agregados'])} a tu lista para ver."
    return confirmacion if resultado['ya_en_la_lista'].empty?

    "#{confirmacion} #{titulos(resultado['ya_en_la_lista'])} ya estaba."
  end

  def self.contenido_quitado(contenido) = "Saqué #{contenido['titulo']} de tu lista para ver."

  def self.no_esta_en_tu_lista(titulo) = "#{titulo} no está en tu lista para ver."

  def self.no_esta_en_el_catalogo(titulo) = "No tenemos \"#{titulo}\" en el catálogo."

  def self.contenido_resumido(contenido) = "#{TIPOS_DE_CONTENIDO.fetch(contenido['tipo'])}: #{contenido['titulo']} (#{contenido['anio']})"

  def self.titulo_de_la_pregunta(texto) = texto[/\A¿Qué te pareció (.+)\?\z/, 1]

  def self.informacion(informacion)
    "#{informacion['titulo']} (#{informacion['anio']})\n" \
      "Dirección: #{informacion['director']}\n" \
      "Actores: #{informacion['actores']}\n" \
      "Puntaje en IMDb: #{informacion['puntaje_imdb']}\n\n" \
      "#{informacion['sinopsis']}"
  end

  def self.titulos(contenidos) = contenidos.map { |contenido| contenido['titulo'] }.join(' y ')
  private_class_method :titulos
end
