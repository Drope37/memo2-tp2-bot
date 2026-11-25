require 'spec_helper'
require_relative 'helpers/bot_client_helpers'

describe 'BotClient' do
  include_context 'with simulated bot services'

  describe 'lista para ver' do
    it 'LV8: muestra los contenidos de la lista para ver' do
      when_groq_answers('ver_lista')
      lista = [{ imdb_id: 'tt0133093', tipo: 'pelicula', titulo: 'Matrix', anio: 1999 }, { imdb_id: 'tt5753856', tipo: 'serie', titulo: 'Dark', anio: 2017 }]
      stub_request(:get, 'https://api.test/lista-para-ver').with(query: { telegram_id: '141733544' }).to_return(status: 200, body: lista.to_json)

      when_i_send_text(token, 'mostrame mi lista')
      envio = then_i_get_text(token, "Tu lista para ver:\n1. Película: Matrix (1999)\n2. Serie: Dark (2017)")

      BotClient.new(token).run_once

      expect(envio).to have_been_requested
    end

    it 'LV9: avisa que la lista para ver está vacía' do
      when_groq_answers('ver_lista')
      stub_request(:get, 'https://api.test/lista-para-ver').with(query: { telegram_id: '141733544' }).to_return(status: 200, body: '[]')

      when_i_send_text(token, 'mostrame mi lista')
      envio = then_i_get_text(token, 'Tu lista para ver está vacía.')

      BotClient.new(token).run_once

      expect(envio).to have_been_requested
    end

    it 'LV11: le pide el mail a una cuenta no registrada que pide su lista para ver' do
      when_groq_answers('ver_lista')
      stub_request(:get, 'https://api.test/lista-para-ver').with(query: { telegram_id: '141733544' }).to_return(status: 403)

      when_i_send_text(token, 'mostrame mi lista')
      envio = then_i_get_text(token, 'Para usar el bot, primero necesito tu mail. ¿Me lo pasás?')

      BotClient.new(token).run_once

      expect(envio).to have_been_requested
    end

    it 'avisa que hubo un problema técnico si la API falla al pedir la lista para ver' do
      when_groq_answers('ver_lista')
      stub_request(:get, 'https://api.test/lista-para-ver').with(query: { telegram_id: '141733544' }).to_return(status: 500)

      when_i_send_text(token, 'mostrame mi lista')
      envio = then_i_get_text(token, 'Hubo un problema técnico, probá de nuevo más tarde.')

      BotClient.new(token).run_once

      expect(envio).to have_been_requested
    end

    it 'LV3: agrega a la lista para ver el contenido que nombra el usuario' do
      when_groq_answers('agregar_a_lista|Dark')
      respuesta = { agregados: [{ imdb_id: 'tt5753856', tipo: 'serie', titulo: 'Dark', anio: 2017 }], ya_en_la_lista: [] }
      stub_request(:post, 'https://api.test/lista-para-ver').with(body: { telegram_id: 141_733_544, titulo: 'Dark' }.to_json).to_return(status: 201, body: respuesta.to_json)

      when_i_send_text(token, 'agregá Dark a mi lista')
      envio = then_i_get_text(token, 'Agregué Dark a tu lista para ver.')

      BotClient.new(token).run_once

      expect(envio).to have_been_requested
    end

    it 'LV7: avisa que el contenido ya está en la lista para ver' do
      when_groq_answers('agregar_a_lista|Dark')
      stub_request(:post, 'https://api.test/lista-para-ver').to_return(status: 409, body: { error: 'El contenido ya está en la lista para ver' }.to_json)

      when_i_send_text(token, 'agregá Dark a mi lista')
      envio = then_i_get_text(token, 'Dark ya está en tu lista para ver.')

      BotClient.new(token).run_once

      expect(envio).to have_been_requested
    end

    it 'LV6: avisa que el título que se pide agregar a la lista no está en el catálogo' do
      when_groq_answers('agregar_a_lista|Gladiator')
      stub_request(:post, 'https://api.test/lista-para-ver').to_return(status: 404, body: { error: 'El contenido no existe' }.to_json)

      when_i_send_text(token, 'agregá Gladiator a mi lista')
      envio = then_i_get_text(token, 'No tenemos "Gladiator" en el catálogo.')

      BotClient.new(token).run_once

      expect(envio).to have_been_requested
    end

    it 'LV4: ofrece elegir entre los contenidos que tienen el título que se pide agregar a la lista' do
      when_groq_answers('agregar_a_lista|Psicosis')
      opciones = [{ imdb_id: 'tt0054215', tipo: 'pelicula', titulo: 'Psicosis', anio: 1960 }, { imdb_id: 'tt0155975', tipo: 'pelicula', titulo: 'Psicosis', anio: 1998 }]
      stub_request(:post, 'https://api.test/lista-para-ver').to_return(status: 300, body: opciones.to_json)

      when_i_send_text(token, 'agregá Psicosis a mi lista')
      envio = then_i_get_options(token, 'Encontré más de un contenido con ese título. ¿Cuál querés?',
                                 [['Película: Psicosis (1960)', 'lista:tt0054215'], ['Película: Psicosis (1998)', 'lista:tt0155975']])

      BotClient.new(token).run_once

      expect(envio).to have_been_requested
    end

    it 'le pide el mail a una cuenta no registrada que pide agregar un título a la lista para ver' do
      when_groq_answers('agregar_a_lista|Dark')
      stub_request(:post, 'https://api.test/lista-para-ver').to_return(status: 403, body: { error: 'La cuenta de Telegram no está registrada' }.to_json)

      when_i_send_text(token, 'agregá Dark a mi lista')
      envio = then_i_get_text(token, 'Para usar el bot, primero necesito tu mail. ¿Me lo pasás?')

      BotClient.new(token).run_once

      expect(envio).to have_been_requested
    end

    it 'avisa que hubo un problema técnico si la API falla al pedir agregar un título a la lista para ver' do
      when_groq_answers('agregar_a_lista|Dark')
      stub_request(:post, 'https://api.test/lista-para-ver').to_return(status: 500)

      when_i_send_text(token, 'agregá Dark a mi lista')
      envio = then_i_get_text(token, 'Hubo un problema técnico, probá de nuevo más tarde.')

      BotClient.new(token).run_once

      expect(envio).to have_been_requested
    end

    it 'LV5: agrega a la lista para ver el contenido elegido con un botón' do
      respuesta = { agregados: [{ imdb_id: 'tt0054215', tipo: 'pelicula', titulo: 'Psicosis', anio: 1960 }], ya_en_la_lista: [] }
      stub_request(:post, 'https://api.test/lista-para-ver').with(body: { telegram_id: 141_733_544, imdb_ids: ['tt0054215'] }.to_json).to_return(status: 201, body: respuesta.to_json)

      when_i_tap_button(token, 'lista:tt0054215', texto_pregunta: 'Encontré más de un contenido con ese título. ¿Cuál querés?')
      envio = then_i_get_text(token, 'Agregué Psicosis a tu lista para ver.')
      respuesta_al_boton = then_i_answer_the_button(token)

      BotClient.new(token).run_once

      expect([envio, respuesta_al_boton]).to all(have_been_requested)
    end

    it 'LV2: agrega a la lista para ver todos los contenidos recomendados con un botón' do
      agregados = [{ imdb_id: 'tt0133093', tipo: 'pelicula', titulo: 'Matrix', anio: 1999 }, { imdb_id: 'tt0095016', tipo: 'pelicula', titulo: 'Duro de Matar', anio: 1988 }]
      pedido = { telegram_id: 141_733_544, imdb_ids: %w[tt0133093 tt0095016] }
      stub_request(:post, 'https://api.test/lista-para-ver').with(body: pedido.to_json).to_return(status: 201, body: { agregados:, ya_en_la_lista: [] }.to_json)

      when_i_tap_button(token, 'lista:tt0133093,tt0095016', texto_pregunta: "Te recomiendo:\n1. Matrix (Acción)\n2. Duro de Matar (Acción)")
      envio = then_i_get_text(token, 'Agregué Matrix y Duro de Matar a tu lista para ver.')
      respuesta_al_boton = then_i_answer_the_button(token)

      BotClient.new(token).run_once

      expect([envio, respuesta_al_boton]).to all(have_been_requested)
    end

    it 'LV12: avisa cuáles ya estaban en la lista para ver al agregar todos los recomendados' do
      respuesta = { agregados: [{ imdb_id: 'tt0095016', tipo: 'pelicula', titulo: 'Duro de Matar', anio: 1988 }],
                    ya_en_la_lista: [{ imdb_id: 'tt0133093', tipo: 'pelicula', titulo: 'Matrix', anio: 1999 }] }
      stub_request(:post, 'https://api.test/lista-para-ver').to_return(status: 201, body: respuesta.to_json)

      when_i_tap_button(token, 'lista:tt0133093,tt0095016', texto_pregunta: "Te recomiendo:\n1. Matrix (Acción)\n2. Duro de Matar (Acción)")
      envio = then_i_get_text(token, 'Agregué Duro de Matar a tu lista para ver. Matrix ya estaba.')
      respuesta_al_boton = then_i_answer_the_button(token)

      BotClient.new(token).run_once

      expect([envio, respuesta_al_boton]).to all(have_been_requested)
    end

    it 'avisa que el contenido elegido con un botón ya está en la lista para ver' do
      stub_request(:post, 'https://api.test/lista-para-ver').to_return(status: 409, body: { error: 'El contenido ya está en la lista para ver' }.to_json)

      when_i_tap_button(token, 'lista:tt0133093', texto_pregunta: "Te recomiendo:\n1. Matrix (Acción)\n2. Duro de Matar (Acción)")
      envio = then_i_get_text(token, 'Ese contenido ya está en tu lista para ver.')
      respuesta_al_boton = then_i_answer_the_button(token)

      BotClient.new(token).run_once

      expect([envio, respuesta_al_boton]).to all(have_been_requested)
    end

    it 'avisa que hubo un problema técnico si la API falla al agregar a la lista para ver con un botón' do
      stub_request(:post, 'https://api.test/lista-para-ver').to_return(status: 500)

      when_i_tap_button(token, 'lista:tt0133093', texto_pregunta: "Te recomiendo:\n1. Matrix (Acción)\n2. Duro de Matar (Acción)")
      envio = then_i_get_text(token, 'Hubo un problema técnico, probá de nuevo más tarde.')
      respuesta_al_boton = then_i_answer_the_button(token)

      BotClient.new(token).run_once

      expect([envio, respuesta_al_boton]).to all(have_been_requested)
    end

    it 'QL1: saca de la lista para ver el contenido que nombra el usuario' do
      when_groq_answers('quitar_de_lista|Matrix')
      quitado = { imdb_id: 'tt0133093', tipo: 'pelicula', titulo: 'Matrix', anio: 1999 }
      stub_request(:delete, 'https://api.test/lista-para-ver').with(query: { telegram_id: '141733544', titulo: 'Matrix' }).to_return(status: 200, body: quitado.to_json)

      when_i_send_text(token, 'sacá Matrix de mi lista')
      envio = then_i_get_text(token, 'Saqué Matrix de tu lista para ver.')

      BotClient.new(token).run_once

      expect(envio).to have_been_requested
    end

    it 'avisa que hubo un problema técnico si la API falla al pedir quitar un título de la lista para ver' do
      when_groq_answers('quitar_de_lista|Matrix')
      stub_request(:delete, 'https://api.test/lista-para-ver').with(query: { telegram_id: '141733544', titulo: 'Matrix' }).to_return(status: 500)

      when_i_send_text(token, 'sacá Matrix de mi lista')
      envio = then_i_get_text(token, 'Hubo un problema técnico, probá de nuevo más tarde.')

      BotClient.new(token).run_once

      expect(envio).to have_been_requested
    end

    it 'QL3: avisa que el contenido que se pide quitar no está en la lista para ver' do
      when_groq_answers('quitar_de_lista|Matrix')
      stub_request(:delete, 'https://api.test/lista-para-ver').with(query: { telegram_id: '141733544', titulo: 'Matrix' })
                                                              .to_return(status: 404, body: { error: 'El contenido no está en la lista para ver' }.to_json)

      when_i_send_text(token, 'sacá Matrix de mi lista')
      envio = then_i_get_text(token, 'Matrix no está en tu lista para ver.')

      BotClient.new(token).run_once

      expect(envio).to have_been_requested
    end

    it 'le pide el mail a una cuenta no registrada que pide quitar un título de la lista para ver' do
      when_groq_answers('quitar_de_lista|Matrix')
      stub_request(:delete, 'https://api.test/lista-para-ver').with(query: { telegram_id: '141733544', titulo: 'Matrix' })
                                                              .to_return(status: 403, body: { error: 'La cuenta de Telegram no está registrada' }.to_json)

      when_i_send_text(token, 'sacá Matrix de mi lista')
      envio = then_i_get_text(token, 'Para usar el bot, primero necesito tu mail. ¿Me lo pasás?')

      BotClient.new(token).run_once

      expect(envio).to have_been_requested
    end

    it 'QL5: ofrece elegir cuál quitar entre los contenidos de la lista que tienen el título pedido' do
      when_groq_answers('quitar_de_lista|Psicosis')
      opciones = [{ imdb_id: 'tt0054215', tipo: 'pelicula', titulo: 'Psicosis', anio: 1960 }, { imdb_id: 'tt0155975', tipo: 'pelicula', titulo: 'Psicosis', anio: 1998 }]
      stub_request(:delete, 'https://api.test/lista-para-ver').with(query: { telegram_id: '141733544', titulo: 'Psicosis' }).to_return(status: 300, body: opciones.to_json)

      when_i_send_text(token, 'sacá Psicosis de mi lista')
      envio = then_i_get_options(token, 'Encontré más de un contenido con ese título. ¿Cuál querés?',
                                 [['Película: Psicosis (1960)', 'quitar:tt0054215'], ['Película: Psicosis (1998)', 'quitar:tt0155975']])

      BotClient.new(token).run_once

      expect(envio).to have_been_requested
    end

    it 'QL6: saca de la lista para ver el contenido elegido con un botón', skip: 'falta que el bot atienda el botón de quitar y se lo pida a la API' do
      quitado = { imdb_id: 'tt0054215', tipo: 'pelicula', titulo: 'Psicosis', anio: 1960 }
      stub_request(:delete, 'https://api.test/lista-para-ver/tt0054215').with(query: { telegram_id: '141733544' }).to_return(status: 200, body: quitado.to_json)

      when_i_tap_button(token, 'quitar:tt0054215', texto_pregunta: 'Encontré más de un contenido con ese título. ¿Cuál querés?')
      envio = then_i_get_text(token, 'Saqué Psicosis de tu lista para ver.')
      respuesta_al_boton = then_i_answer_the_button(token)

      BotClient.new(token).run_once

      expect([envio, respuesta_al_boton]).to all(have_been_requested)
    end
  end
end
