module Mensajes
  def self.lista_de_contenidos(contenidos)
    contenidos.map { |contenido| "- #{contenido['titulo']} (#{contenido['generos'].join(', ')})" }.join("\n")
  end

  def self.novedades(novedades)
    return 'No hay novedades esta semana.' if novedades.empty?

    "Novedades de la semana:\n#{lista_de_contenidos(novedades)}"
  end

  def self.recomendacion(recomendados, genero)
    return "Ya viste todo lo que tenemos de #{genero}." if recomendados.empty?

    "Te recomiendo:\n#{lista_de_contenidos(recomendados)}"
  end

  def self.pregunta_de_calificacion(titulo) = "¿Qué te pareció #{titulo}?"

  def self.teclado_de_calificacion(imdb_id)
    botones = (1..5).map do |puntaje|
      Telegram::Bot::Types::InlineKeyboardButton.new(text: puntaje.to_s, callback_data: "calificar:#{imdb_id}:#{puntaje}")
    end
    Telegram::Bot::Types::InlineKeyboardMarkup.new(inline_keyboard: [botones])
  end

  def self.titulo_de_la_pregunta(texto) = texto[/\A¿Qué te pareció (.+)\?\z/, 1]

  def self.informacion(informacion)
    "#{informacion['titulo']} (#{informacion['anio']})\n" \
      "Dirección: #{informacion['director']}\n" \
      "Actores: #{informacion['actores']}\n" \
      "Puntaje en IMDb: #{informacion['puntaje_imdb']}\n\n" \
      "#{informacion['sinopsis']}"
  end
end
