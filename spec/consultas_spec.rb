require 'spec_helper'
require_relative 'helpers/bot_client_helpers'

describe 'BotClient' do
  include_context 'with simulated bot services'

  describe 'novedades semanales' do
    it 'NS1: muestra una novedad con su género' do
      stub_request(:get, 'https://api.test/novedades/semanales')
        .with(query: { telegram_id: '141733544' })
        .to_return(status: 200, body: [{ titulo: 'Matrix', generos: ['Acción'], capitulos_nuevos: false, temporada: nil }].to_json)

      when_i_send_text(token, 'novedades')
      envio = then_i_get_text(token, "Novedades de la semana:\n- Matrix (Acción)")

      BotClient.new(token).run_once

      expect(envio).to have_been_requested
    end

    it 'NS7: avisa que no hay novedades' do
      stub_request(:get, 'https://api.test/novedades/semanales')
        .with(query: { telegram_id: '141733544' })
        .to_return(status: 200, body: [].to_json)

      when_i_send_text(token, 'novedades')
      envio = then_i_get_text(token, 'No hay novedades esta semana.')

      BotClient.new(token).run_once

      expect(envio).to have_been_requested
    end

    it 'NS2 y NS8: muestra varias novedades en el orden en que las manda la API' do
      novedades = [{ titulo: 'Matrix', generos: ['Ciencia ficción'], capitulos_nuevos: false, temporada: nil },
                   { titulo: 'Gladiador', generos: ['Acción'], capitulos_nuevos: false, temporada: nil },
                   { titulo: 'Duro de matar', generos: ['Acción'], capitulos_nuevos: false, temporada: nil }]
      stub_request(:get, 'https://api.test/novedades/semanales')
        .with(query: { telegram_id: '141733544' }).to_return(status: 200, body: novedades.to_json)

      when_i_send_text(token, 'novedades')
      envio = then_i_get_text(token, "Novedades de la semana:\n- Matrix (Ciencia ficción)\n- Gladiador (Acción)\n- Duro de matar (Acción)")

      BotClient.new(token).run_once

      expect(envio).to have_been_requested
    end

    it 'NS10: le pide el mail a una cuenta no registrada' do
      stub_request(:get, 'https://api.test/novedades/semanales')
        .with(query: { telegram_id: '141733544' })
        .to_return(status: 403, body: { error: 'El usuario no está registrado' }.to_json)

      when_i_send_text(token, 'novedades')
      envio = then_i_get_text(token, 'Para usar el bot, primero necesito tu mail. ¿Me lo pasás?')

      BotClient.new(token).run_once

      expect(envio).to have_been_requested
    end

    it 'avisa que hubo un problema técnico si novedades responde con error' do
      stub_request(:get, 'https://api.test/novedades/semanales')
        .with(query: { telegram_id: '141733544' })
        .to_return(status: 502, body: '<html>Bad Gateway</html>')

      when_i_send_text(token, 'novedades')
      envio = then_i_get_text(token, 'Hubo un problema técnico, probá de nuevo más tarde.')

      BotClient.new(token).run_once

      expect(envio).to have_been_requested
    end

    it 'NS11: muestra los capítulos nuevos de una temporada de una serie' do
      novedades = [{ titulo: 'Dark', generos: ['Ciencia ficción'], capitulos_nuevos: true, temporada: 2 }]
      stub_request(:get, 'https://api.test/novedades/semanales')
        .with(query: { telegram_id: '141733544' }).to_return(status: 200, body: novedades.to_json)

      when_i_send_text(token, 'novedades')
      envio = then_i_get_text(token, "Novedades de la semana:\n- Dark - Temporada 2 capítulos nuevos (Ciencia ficción)")

      BotClient.new(token).run_once

      expect(envio).to have_been_requested
    end

    it 'NS12: muestra los capítulos nuevos de una miniserie' do
      novedades = [{ titulo: 'Chernobyl', generos: ['Drama'], capitulos_nuevos: true, temporada: nil }]
      stub_request(:get, 'https://api.test/novedades/semanales')
        .with(query: { telegram_id: '141733544' }).to_return(status: 200, body: novedades.to_json)

      when_i_send_text(token, 'novedades')
      envio = then_i_get_text(token, "Novedades de la semana:\n- Chernobyl - capítulos nuevos (Drama)")

      BotClient.new(token).run_once

      expect(envio).to have_been_requested
    end

    { 'HTML' => '<html>Bad Gateway</html>', 'un objeto JSON' => '{}' }.each do |formato, cuerpo|
      it "issue-41-json: avisa si novedades devuelve #{formato} con HTTP 200" do
        stub_request(:get, 'https://api.test/novedades/semanales')
          .with(query: { telegram_id: '141733544' })
          .to_return(status: 200, body: cuerpo)
        when_i_send_text(token, 'novedades')
        aviso = then_i_get_text(token, 'Hubo un problema técnico, probá de nuevo más tarde.')
        sin_novedades = then_i_get_text(token, 'No hay novedades esta semana.')

        BotClient.new(token).run_once

        expect(aviso).to have_been_requested.once
        expect(sin_novedades).not_to have_been_requested
      end
    end

    it 'issue-41: avisa si novedades agota el tiempo de espera de la API y atiende el pedido siguiente' do
      stub_request(:get, 'https://api.test/novedades/semanales')
        .with(query: { telegram_id: '141733544' })
        .to_timeout.then.to_return(status: 200, body: '[]')
      when_i_send_text(token, 'novedades', 'novedades')
      aviso = then_i_get_text(token, 'Hubo un problema técnico, probá de nuevo más tarde.')
      novedades = then_i_get_text(token, 'No hay novedades esta semana.')

      BotClient.new(token).run_once

      expect([aviso, novedades]).to all(have_been_requested)
    end
  end

  describe 'lenguaje natural' do
    it 'LN1: muestra las novedades si se las piden con otras palabras' do
      when_groq_answers('novedades_semanales')
      stub_request(:get, 'https://api.test/novedades/semanales')
        .with(query: { telegram_id: '141733544' })
        .to_return(status: 200, body: [{ titulo: 'Matrix', generos: ['Acción'], capitulos_nuevos: false, temporada: nil }].to_json)

      when_i_send_text(token, '¿qué hay de nuevo esta semana?')
      envio = then_i_get_text(token, "Novedades de la semana:\n- Matrix (Acción)")

      BotClient.new(token).run_once

      expect(envio).to have_been_requested
    end

    it 'pide el mail a una cuenta no registrada que pide las novedades con otras palabras' do
      when_groq_answers('novedades_semanales')
      stub_request(:get, 'https://api.test/novedades/semanales')
        .with(query: { telegram_id: '141733544' })
        .to_return(status: 403, body: { error: 'La cuenta de Telegram no está registrada' }.to_json)

      when_i_send_text(token, '¿qué hay de nuevo esta semana?')
      envio = then_i_get_text(token, 'Para usar el bot, primero necesito tu mail. ¿Me lo pasás?')

      BotClient.new(token).run_once

      expect(envio).to have_been_requested
    end

    it 'issue-41-groq: avisa si el clasificador agota su tiempo de espera' do
      stub_request(:post, ENV.fetch('GROQ_URL')).to_timeout
      when_i_send_text(token, '¿qué hay de nuevo esta semana?')
      aviso = then_i_get_text(token, 'Hubo un problema técnico, probá de nuevo más tarde.')

      BotClient.new(token).run_once

      expect(aviso).to have_been_requested.once
    end

    it 'avisa si el clasificador pierde la conexión' do
      stub_request(:post, ENV.fetch('GROQ_URL')).to_raise(Faraday::ConnectionFailed)
      when_i_send_text(token, '¿qué hay de nuevo esta semana?')
      aviso = then_i_get_text(token, 'Hubo un problema técnico, probá de nuevo más tarde.')

      BotClient.new(token).run_once

      expect(aviso).to have_been_requested.once
    end

    {
      'HTML' => '<html>Bad Gateway</html>',
      'JSON sin etiqueta' => { choices: [{ message: {} }] }.to_json,
      'una etiqueta vacía' => { choices: [{ message: { content: ' ' } }] }.to_json,
      'una etiqueta numérica' => { choices: [{ message: { content: 42 } }] }.to_json
    }.each do |descripcion, cuerpo|
      it "avisa si el clasificador devuelve #{descripcion}" do
        stub_request(:post, ENV.fetch('GROQ_URL')).to_return(status: 200, body: cuerpo)
        stub_request(:get, 'https://api.test/usuarios?telegram_id=141733544').to_return(status: 200, body: '[]')
        when_i_send_text(token, '¿qué hay de nuevo esta semana?')
        aviso = then_i_get_text(token, 'Hubo un problema técnico, probá de nuevo más tarde.')
        bienvenida = then_i_get_text(token, Mensajes::MENSAJE_BIENVENIDA)

        BotClient.new(token).run_once

        expect(aviso).to have_been_requested.once
        expect(bienvenida).not_to have_been_requested
      end
    end

    it 'avisa que hubo un problema técnico si falla el clasificador' do
      stub_request(:post, 'https://api.groq.com/openai/v1/chat/completions').to_return(status: 429)

      when_i_send_text(token, '¿qué hay de nuevo esta semana?')
      envio = then_i_get_text(token, 'Hubo un problema técnico, probá de nuevo más tarde.')

      BotClient.new(token).run_once

      expect(envio).to have_been_requested
    end
  end

  describe 'recomendación por género' do
    it 'RG1: recomienda dos contenidos del género que se pide con otras palabras' do
      when_groq_answers('recomendacion|Acción')
      recomendados = [{ imdb_id: 'tt0133093', titulo: 'Matrix', generos: ['Acción'] }, { imdb_id: 'tt0095016', titulo: 'Duro de Matar', generos: ['Acción'] }]
      stub_request(:get, 'https://api.test/recomendaciones').with(query: { telegram_id: '141733544', genero: 'Acción' }).to_return(status: 200, body: recomendados.to_json)

      when_i_send_text(token, 'recomendame una de acción')
      envio = then_i_get_keyboard(token, "Te recomiendo:\n1. Matrix (Acción)\n2. Duro de Matar (Acción)",
                                  [[['Agregar 1', 'lista:tt0133093'], ['Agregar 2', 'lista:tt0095016']], [['Agregar todas', 'lista:tt0133093,tt0095016']]])

      BotClient.new(token).run_once

      expect(envio).to have_been_requested
    end

    it 'RG4: avisa que ya vió todo lo del género' do
      when_groq_answers('recomendacion|Acción')
      stub_request(:get, 'https://api.test/recomendaciones').with(query: { telegram_id: '141733544', genero: 'Acción' }).to_return(status: 200, body: [].to_json)

      when_i_send_text(token, 'recomendame una de acción')
      envio = then_i_get_text(token, 'Ya viste todo lo que tenemos de Acción.')

      BotClient.new(token).run_once

      expect(envio).to have_been_requested
    end

    it 'RG8: avisa que no hay contenido de un género no configurado' do
      when_groq_answers('recomendacion|Comedia')
      stub_request(:get, 'https://api.test/recomendaciones').with(query: { telegram_id: '141733544', genero: 'Comedia' }).to_return(status: 400, body: { error: 'Uno o más géneros no están configurados en el sistema' }.to_json)

      when_i_send_text(token, 'recomendame una comedia')
      envio = then_i_get_text(token, 'No tenemos contenido del género Comedia.')

      BotClient.new(token).run_once

      expect(envio).to have_been_requested
    end

    it 'GR9: le pide el mail a una cuenta no registrada' do
      when_groq_answers('recomendacion|Acción')
      stub_request(:get, 'https://api.test/recomendaciones').with(query: { telegram_id: '141733544', genero: 'Acción' }).to_return(status: 403, body: { error: 'La cuenta de Telegram no está registrada' }.to_json)

      when_i_send_text(token, 'recomendame una de acción')
      envio = then_i_get_text(token, 'Para usar el bot, primero necesito tu mail. ¿Me lo pasás?')

      BotClient.new(token).run_once

      expect(envio).to have_been_requested
    end

    it 'avisa que hubo un problema técnico si la API falla al pedir la recomendación' do
      when_groq_answers('recomendacion|Acción')
      stub_request(:get, 'https://api.test/recomendaciones').with(query: { telegram_id: '141733544', genero: 'Acción' }).to_return(status: 500)

      when_i_send_text(token, 'recomendame una de acción')
      envio = then_i_get_text(token, 'Hubo un problema técnico, probá de nuevo más tarde.')

      BotClient.new(token).run_once

      expect(envio).to have_been_requested
    end

    it 'issue-41: avisa si no hay conexión al pedir una recomendación' do
      when_groq_answers('recomendacion|Acción')
      stub_request(:get, 'https://api.test/recomendaciones')
        .with(query: { telegram_id: '141733544', genero: 'Acción' })
        .to_raise(Faraday::ConnectionFailed)
      when_i_send_text(token, 'recomendame una de acción')
      envio = then_i_get_text(token, 'Hubo un problema técnico, probá de nuevo más tarde.')

      BotClient.new(token).run_once

      expect(envio).to have_been_requested.once
    end
  end

  describe 'recomendación cruzada' do
    it 'muestra las recomendaciones cruzadas cuando el usuario no pide un género específico' do
      when_i_send_text(token, 'recomendame algo')
      when_groq_answers('recomendacion')
      recomendados = [{ imdb_id: 'tt0120338', titulo: 'Titanic', generos: ['Romance'] }, { imdb_id: 'tt0172495', titulo: 'Gladiador', generos: ['Acción'] }]
      consulta = stub_request(:get, 'https://api.test/recomendaciones').with(query: { telegram_id: '141733544' }).to_return(status: 200, body: recomendados.to_json)
      envio = then_i_get_keyboard(token, "Te recomiendo:\n1. Titanic (Romance)\n2. Gladiador (Acción)",
                                  [[['Agregar 1', 'lista:tt0120338'], ['Agregar 2', 'lista:tt0172495']], [['Agregar todas', 'lista:tt0120338,tt0172495']]])

      BotClient.new(token).run_once

      expect([consulta, envio]).to all(have_been_requested)
    end

    it 'sugiere pedir novedades no hay recomendaciones cruzadas' do
      when_groq_answers('recomendacion')
      stub_request(:get, 'https://api.test/recomendaciones').with(query: { telegram_id: '141733544' }).to_return(status: 200, body: [].to_json)

      when_i_send_text(token, 'recomendame algo')
      envio = then_i_get_text(token, 'Todavía no tengo una recomendación para vos. Si querés, preguntame por las novedades de la semana.')

      BotClient.new(token).run_once

      expect(envio).to have_been_requested
    end

    it 'le pide el mail a una cuenta no registrada que pide una recomendación cruzada' do
      when_groq_answers('recomendacion')
      stub_request(:get, 'https://api.test/recomendaciones')
        .with(query: { telegram_id: '141733544' }).to_return(status: 403)

      when_i_send_text(token, 'recomendame algo')
      envio = then_i_get_text(token, 'Para usar el bot, primero necesito tu mail. ¿Me lo pasás?')

      BotClient.new(token).run_once

      expect(envio).to have_been_requested
    end

    it 'avisa si la API falla al pedir una recomendación cruzada' do
      when_groq_answers('recomendacion')
      stub_request(:get, 'https://api.test/recomendaciones')
        .with(query: { telegram_id: '141733544' }).to_return(status: 500)

      when_i_send_text(token, 'recomendame algo')
      envio = then_i_get_text(token, 'Hubo un problema técnico, probá de nuevo más tarde.')

      BotClient.new(token).run_once

      expect(envio).to have_been_requested
    end
  end

  describe 'información de un contenido' do
    before :each do
      when_groq_translates('A hacker discovers that the world he lives in is a simulation.', 'Un hacker descubre que el mundo en el que vive es una simulación.')
    end

    let(:informacion_de_matrix) do
      { titulo: 'The Matrix', anio: '1999', director: 'Lana Wachowski, Lilly Wachowski', actores: 'Keanu Reeves, Laurence Fishburne, Carrie-Anne Moss',
        sinopsis: 'A hacker discovers that the world he lives in is a simulation.', puntaje_imdb: '8.7' }
    end

    let(:mensaje_de_matrix) do
      "The Matrix (1999)\n" \
        "Dirección: Lana Wachowski, Lilly Wachowski\n" \
        "Actores: Keanu Reeves, Laurence Fishburne, Carrie-Anne Moss\n" \
        "Puntaje en IMDb: 8.7\n\n" \
        'Un hacker descubre que el mundo en el que vive es una simulación.'
    end

    it 'IC1: muestra la información de una película' do
      when_groq_answers('informacion|Matrix')
      stub_request(:get, 'https://api.test/contenidos/informacion').with(query: { titulo: 'Matrix', telegram_id: '141733544' }).to_return(status: 200, body: informacion_de_matrix.to_json)

      when_i_send_text(token, '¿De qué se trata Matrix?')
      envio = then_i_get_text(token, mensaje_de_matrix)

      BotClient.new(token).run_once

      expect(envio).to have_been_requested
    end

    it 'IC10: le pide el mail a una cuenta no registrada' do
      when_groq_answers('informacion|Matrix')
      stub_request(:get, 'https://api.test/contenidos/informacion').with(query: { titulo: 'Matrix', telegram_id: '141733544' })
                                                                   .to_return(status: 403, body: { error: 'La cuenta de Telegram no está registrada' }.to_json)

      when_i_send_text(token, '¿De qué se trata Matrix?')
      envio = then_i_get_text(token, 'Para usar el bot, primero necesito tu mail. ¿Me lo pasás?')

      BotClient.new(token).run_once

      expect(envio).to have_been_requested
    end

    it 'IC5: avisa que el contenido pedido no está en el catálogo' do
      when_groq_answers('informacion|Gladiator')
      stub_request(:get, 'https://api.test/contenidos/informacion').with(query: { titulo: 'Gladiator', telegram_id: '141733544' })
                                                                   .to_return(status: 404, body: { error: 'El contenido no existe' }.to_json)

      when_i_send_text(token, '¿De qué se trata Gladiator?')
      envio = then_i_get_text(token, 'No tenemos "Gladiator" en el catálogo.')

      BotClient.new(token).run_once

      expect(envio).to have_been_requested
    end

    it 'avisa que hubo un problema técnico si la API falla al pedir información' do
      when_groq_answers('informacion|Matrix')
      stub_request(:get, 'https://api.test/contenidos/informacion').with(query: { titulo: 'Matrix', telegram_id: '141733544' }).to_return(status: 503)

      when_i_send_text(token, '¿De qué se trata Matrix?')
      envio = then_i_get_text(token, 'Hubo un problema técnico, probá de nuevo más tarde.')

      BotClient.new(token).run_once

      expect(envio).to have_been_requested
    end

    it 'IC11: muestra el póster y la información de un contenido con póster' do
      when_groq_answers('informacion|Matrix')
      stub_request(:get, 'https://api.test/contenidos/informacion').with(query: { titulo: 'Matrix', telegram_id: '141733544' })
                                                                   .to_return(status: 200, body: informacion_de_matrix.merge(poster: 'https://posters.test/matrix.jpg').to_json)

      when_i_send_text(token, '¿De qué se trata Matrix?')
      poster = then_i_get_photo(token, 'https://posters.test/matrix.jpg')
      envio = then_i_get_text(token, mensaje_de_matrix)

      BotClient.new(token).run_once

      expect([poster, envio]).to all(have_been_requested)
    end

    it 'IC12: muestra solo la información de un contenido sin póster' do
      when_groq_answers('informacion|Matrix')
      stub_request(:get, 'https://api.test/contenidos/informacion').with(query: { titulo: 'Matrix', telegram_id: '141733544' })
                                                                   .to_return(status: 200, body: informacion_de_matrix.merge(poster: nil).to_json)

      when_i_send_text(token, '¿De qué se trata Matrix?')
      envio = then_i_get_text(token, mensaje_de_matrix)

      BotClient.new(token).run_once

      expect(envio).to have_been_requested
      expect(a_request(:post, "https://api.telegram.org/bot#{token}/sendPhoto")).not_to have_been_made
    end

    it 'muestra la información aunque Telegram rechace el póster' do
      when_groq_answers('informacion|Matrix')
      stub_request(:get, 'https://api.test/contenidos/informacion').with(query: { titulo: 'Matrix', telegram_id: '141733544' })
                                                                   .to_return(status: 200, body: informacion_de_matrix.merge(poster: 'https://posters.test/roto.jpg').to_json)

      when_i_send_text(token, '¿De qué se trata Matrix?')
      then_telegram_rejects_photo(token, 'https://posters.test/roto.jpg')
      envio = then_i_get_text(token, mensaje_de_matrix)

      BotClient.new(token).run_once

      expect(envio).to have_been_requested
    end

    it 'IC13: muestra la sinopsis traducida al español' do
      when_groq_answers('informacion|Matrix')
      when_groq_translates('A hacker discovers that the world he lives in is a simulation.', 'Un hacker descubre que el mundo en el que vive es una simulación.')
      stub_request(:get, 'https://api.test/contenidos/informacion').with(query: { titulo: 'Matrix', telegram_id: '141733544' }).to_return(status: 200, body: informacion_de_matrix.to_json)

      when_i_send_text(token, '¿De qué se trata Matrix?')
      envio = then_i_get_text(token, mensaje_de_matrix.sub('A hacker discovers that the world he lives in is a simulation.', 'Un hacker descubre que el mundo en el que vive es una simulación.'))

      BotClient.new(token).run_once

      expect(envio).to have_been_requested
    end

    it 'issue-41-traduccion: muestra la sinopsis original si Groq agota la espera al traducir' do
      when_groq_answers('informacion|Matrix')
      traduccion = stub_request(:post, ENV.fetch('GROQ_URL')).with(body: /A hacker discovers/).to_timeout
      stub_request(:get, 'https://api.test/contenidos/informacion').with(query: { titulo: 'Matrix', telegram_id: '141733544' }).to_return(status: 200, body: informacion_de_matrix.to_json)
      when_i_send_text(token, '¿De qué se trata Matrix?')
      envio = then_i_get_text(token, mensaje_de_matrix.sub('Un hacker descubre que el mundo en el que vive es una simulación.', informacion_de_matrix.fetch(:sinopsis)))

      BotClient.new(token).run_once

      expect([traduccion, envio]).to all(have_been_requested.once)
    end

    it 'issue-41-traduccion: muestra la sinopsis original si Groq devuelve HTML al traducir' do
      when_groq_answers('informacion|Matrix')
      traduccion = stub_request(:post, ENV.fetch('GROQ_URL'))
                   .with(body: /A hacker discovers/)
                   .to_return(status: 200, body: '<html>Bad Gateway</html>')
      stub_request(:get, 'https://api.test/contenidos/informacion').with(query: { titulo: 'Matrix', telegram_id: '141733544' }).to_return(status: 200, body: informacion_de_matrix.to_json)
      when_i_send_text(token, '¿De qué se trata Matrix?')
      envio = then_i_get_text(token, mensaje_de_matrix.sub('Un hacker descubre que el mundo en el que vive es una simulación.', informacion_de_matrix.fetch(:sinopsis)))

      BotClient.new(token).run_once

      expect([traduccion, envio]).to all(have_been_requested.once)
    end

    it 'IC14: muestra la sinopsis en inglés, como la tiene OMDb, si la traducción falla' do
      when_groq_answers('informacion|Matrix')
      when_groq_fails_to_translate('A hacker discovers that the world he lives in is a simulation.')
      stub_request(:get, 'https://api.test/contenidos/informacion').with(query: { titulo: 'Matrix', telegram_id: '141733544' }).to_return(status: 200, body: informacion_de_matrix.to_json)

      when_i_send_text(token, '¿De qué se trata Matrix?')
      envio = then_i_get_text(token, mensaje_de_matrix.sub('Un hacker descubre que el mundo en el que vive es una simulación.', 'A hacker discovers that the world he lives in is a simulation.'))

      BotClient.new(token).run_once

      expect(envio).to have_been_requested
    end

    it 'IC6: avisa que no encontró información si OMDb no la tiene' do
      when_groq_answers('informacion|Matrix')
      stub_request(:get, 'https://api.test/contenidos/informacion').with(query: { titulo: 'Matrix', telegram_id: '141733544' })
                                                                   .to_return(status: 404, body: { error: 'No hay información del contenido' }.to_json)

      when_i_send_text(token, '¿De qué se trata Matrix?')
      envio = then_i_get_text(token, 'No encontré información sobre "Matrix".')

      BotClient.new(token).run_once

      expect(envio).to have_been_requested
    end

    it 'IC8: ofrece elegir entre los contenidos que tienen el mismo título' do
      when_groq_answers('informacion|Psicosis')
      opciones = [{ imdb_id: 'tt0054215', tipo: 'pelicula', titulo: 'Psicosis', anio: 1960 }, { imdb_id: 'tt0155975', tipo: 'pelicula', titulo: 'Psicosis', anio: 1998 }]
      stub_request(:get, 'https://api.test/contenidos/informacion').with(query: { titulo: 'Psicosis', telegram_id: '141733544' }).to_return(status: 300, body: opciones.to_json)

      when_i_send_text(token, '¿De qué se trata Psicosis?')
      envio = then_i_get_options(token, 'Encontré más de un contenido con ese título. ¿Cuál querés?',
                                 [['Película: Psicosis (1960)', 'info:tt0054215'], ['Película: Psicosis (1998)', 'info:tt0155975']])

      BotClient.new(token).run_once

      expect(envio).to have_been_requested
    end

    it 'IC9: muestra la información del contenido elegido con un botón' do
      stub_request(:get, 'https://api.test/contenidos/tt0133093/informacion').with(query: { telegram_id: '141733544' }).to_return(status: 200, body: informacion_de_matrix.to_json)

      when_i_tap_button(token, 'info:tt0133093', texto_pregunta: 'Encontré más de un contenido con ese título. ¿Cuál querés?')
      envio = then_i_get_text(token, mensaje_de_matrix)
      respuesta_al_boton = then_i_answer_the_button(token)

      BotClient.new(token).run_once

      expect([envio, respuesta_al_boton]).to all(have_been_requested)
    end

    it 'avisa que hubo un problema técnico si la API falla al pedir el contenido elegido' do
      stub_request(:get, 'https://api.test/contenidos/tt0133093/informacion').with(query: { telegram_id: '141733544' }).to_return(status: 503)

      when_i_tap_button(token, 'info:tt0133093', texto_pregunta: 'Encontré más de un contenido con ese título. ¿Cuál querés?')
      envio = then_i_get_text(token, 'Hubo un problema técnico, probá de nuevo más tarde.')
      respuesta_al_boton = then_i_answer_the_button(token)

      BotClient.new(token).run_once

      expect([envio, respuesta_al_boton]).to all(have_been_requested)
    end

    it 'avisa que no encontró información del contenido elegido si OMDb no la tiene' do
      stub_request(:get, 'https://api.test/contenidos/tt0133093/informacion').with(query: { telegram_id: '141733544' })
                                                                             .to_return(status: 404, body: { error: 'No hay información del contenido' }.to_json)

      when_i_tap_button(token, 'info:tt0133093', texto_pregunta: 'Encontré más de un contenido con ese título. ¿Cuál querés?')
      envio = then_i_get_text(token, 'No encontré información sobre ese contenido.')
      respuesta_al_boton = then_i_answer_the_button(token)

      BotClient.new(token).run_once

      expect([envio, respuesta_al_boton]).to all(have_been_requested)
    end

    it 'muestra el tipo de cada opción cuando el título se repite entre contenidos de distinto tipo' do
      when_groq_answers('informacion|Psicosis')
      opciones = [{ imdb_id: 'tt0054215', tipo: 'pelicula', titulo: 'Psicosis', anio: 1960 }, { imdb_id: 'tt5000001', tipo: 'serie', titulo: 'Psicosis', anio: 2017 },
                  { imdb_id: 'tt5000002', tipo: 'miniserie', titulo: 'Psicosis', anio: 2019 }]
      stub_request(:get, 'https://api.test/contenidos/informacion').with(query: { titulo: 'Psicosis', telegram_id: '141733544' }).to_return(status: 300, body: opciones.to_json)

      when_i_send_text(token, '¿De qué se trata Psicosis?')
      envio = then_i_get_options(token, 'Encontré más de un contenido con ese título. ¿Cuál querés?',
                                 [['Película: Psicosis (1960)', 'info:tt0054215'], ['Serie: Psicosis (2017)', 'info:tt5000001'], ['Miniserie: Psicosis (2019)', 'info:tt5000002']])

      BotClient.new(token).run_once

      expect(envio).to have_been_requested
    end

    it 'issue-41: avisa y confirma el botón de información si no hay conexión' do
      stub_request(:get, 'https://api.test/contenidos/tt0133093/informacion')
        .with(query: { telegram_id: '141733544' })
        .to_raise(Faraday::ConnectionFailed)
      when_i_tap_button(token, 'info:tt0133093')
      envio = then_i_get_text(token, 'Hubo un problema técnico, probá de nuevo más tarde.')
      respuesta_al_boton = then_i_answer_the_button(token)

      BotClient.new(token).run_once

      expect([envio, respuesta_al_boton]).to all(have_been_requested.once)
    end
  end
end
