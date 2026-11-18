require "#{File.dirname(__FILE__)}/../lib/routing"
require "#{File.dirname(__FILE__)}/../lib/version"
require_relative 'conector_api'
require_relative 'clasificador_groq'
require_relative 'fiu_flix'

class Routes
  include Routing

  MENSAJE_ERROR_TECNICO = 'Hubo un problema técnico, probá de nuevo más tarde.'.freeze
  MENSAJE_BIENVENIDA = '¡Hola! Soy el bot de FiuFlix 🎬 Para empezar, pasame el mail con el que estás registrado en Netflix.'.freeze
  MENSAJE_PEDIR_MAIL = 'Para usar el bot, primero necesito tu mail. ¿Me lo pasás?'.freeze

  def self.saludar(bot, message, texto_para_registrado)
    fiu_flix = FiuFlix.new(ConectorApi.new(ENV.fetch('API_URL')))
    texto = fiu_flix.necesita_mail?(message.chat.id) ? MENSAJE_BIENVENIDA : texto_para_registrado
    bot.api.send_message(chat_id: message.chat.id, text: texto)
  rescue ErrorDeApi
    bot.api.send_message(chat_id: message.chat.id, text: MENSAJE_ERROR_TECNICO)
  end

  def self.pregunta_de_calificacion(titulo) = "¿Qué te pareció #{titulo}?"

  def self.titulo_de_la_pregunta(texto) = texto[/\A¿Qué te pareció (.+)\?\z/, 1]

  def self.preguntar_calificacion(bot, pendiente)
    botones = (1..5).map do |puntaje|
      Telegram::Bot::Types::InlineKeyboardButton.new(text: puntaje.to_s, callback_data: "calificar:#{pendiente['imdb_id']}:#{puntaje}")
    end
    teclado = Telegram::Bot::Types::InlineKeyboardMarkup.new(inline_keyboard: [botones])
    bot.api.send_message(chat_id: pendiente['telegram_id'], text: pregunta_de_calificacion(pendiente['titulo']), reply_markup: teclado)
  rescue Telegram::Bot::Exceptions::ResponseError => e
    SemanticLogger['Routes'].error("No se pudo preguntar la calificación pendiente #{pendiente['id']}: #{e.message}")
    raise PreguntaFallidaError
  end

  def self.pedido_de(message)
    return Pedido.new(:otra) if message.text.nil?

    clasificador = ClasificadorGroq.new(api_key: ENV.fetch('GROQ_API_KEY'), modelo: ENV.fetch('GROQ_MODEL'))
    FiuFlix.new(ConectorApi.new(ENV.fetch('API_URL')), clasificador:).interpretar(message.text)
  end

  def self.mostrar_novedades(bot, message)
    fiu_flix = FiuFlix.new(ConectorApi.new(ENV.fetch('API_URL')))
    novedades = fiu_flix.novedades_semanales(message.chat.id)
    bot.api.send_message(chat_id: message.chat.id, text: texto_de_novedades(novedades))
  rescue UsuarioNoRegistradoError
    bot.api.send_message(chat_id: message.chat.id, text: MENSAJE_PEDIR_MAIL)
  end

  def self.texto_de_novedades(novedades)
    return 'No hay novedades esta semana.' if novedades.empty?

    lineas = novedades.map { |novedad| "- #{novedad['titulo']} (#{novedad['generos'].join(', ')})" }
    "Novedades de la semana:\n#{lineas.join("\n")}"
  end

  def self.mostrar_recomendacion(bot, message, genero)
    fiu_flix = FiuFlix.new(ConectorApi.new(ENV.fetch('API_URL')))
    recomendados = fiu_flix.recomendacion(message.chat.id, genero)
    bot.api.send_message(chat_id: message.chat.id, text: texto_de_recomendacion(recomendados, genero))
  rescue GeneroNoConfiguradoError
    bot.api.send_message(chat_id: message.chat.id, text: "No tenemos contenido del género #{genero}.")
  end

  def self.texto_de_recomendacion(recomendados, genero)
    return "Ya viste todo lo que tenemos de #{genero}." if recomendados.empty?

    lineas = recomendados.map { |contenido| "- #{contenido['titulo']} (#{contenido['generos'].join(', ')})" }
    "Te recomiendo:\n#{lineas.join("\n")}"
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
    else saludar(bot, message, 'Perdón, no puedo responder sobre eso.')
    end
  rescue ErrorDeClasificador
    bot.api.send_message(chat_id: message.chat.id, text: MENSAJE_ERROR_TECNICO)
  end

  on_message_pattern(/\A(?<email>.*@.*)\z/) do |bot, message, args|
    fiu_flix = FiuFlix.new(ConectorApi.new(ENV.fetch('API_URL')))
    texto = if fiu_flix.registrar(message.chat.id, args['email'])
              "¡Listo! Quedaste registrado con #{args['email']}."
            else
              MENSAJE_ERROR_TECNICO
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
    fiu_flix = FiuFlix.new(ConectorApi.new(ENV.fetch('API_URL')))
    calificacion = fiu_flix.calificar(callback.message.chat.id, args['imdb_id'], args['puntaje'].to_i)
    bot.api.send_message(chat_id: callback.message.chat.id, text: "¡Gracias! Registré tu calificación de #{calificacion['titulo']}: #{args['puntaje']}.")
  rescue ContenidoYaCalificadoError
    bot.api.send_message(chat_id: callback.message.chat.id, text: "Ya calificaste #{titulo_de_la_pregunta(callback.message.text)}.")
  rescue ErrorDeApi
    bot.api.send_message(chat_id: callback.message.chat.id, text: MENSAJE_ERROR_TECNICO)
  ensure
    bot.api.answer_callback_query(callback_query_id: callback.id)
  end

  on_message 'novedades' do |bot, message|
    mostrar_novedades(bot, message)
  end
end
