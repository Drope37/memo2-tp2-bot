require 'spec_helper'
require 'web_mock'
require_relative '../app/conector_api'

describe ConectorApi do
  let(:api_url) { 'http://fake_url.com' }
  let(:usuario_url) { "#{api_url}/usuarios?telegram_id=141733544" } # URL de ejemplo para el usuario con ID 141733544
  let(:conector_api) { described_class.new(api_url) }

  it 'issue-41-json: rechaza un alta de usuario sin el JSON de confirmación' do
    stub_request(:post, "#{api_url}/usuarios").to_return(status: 201, body: '')

    expect { conector_api.registrar(141_733_544, 'juan@mail.com') }.to raise_error(ErrorDeApi)
  end

  it 'issue-41-json: rechaza el HTML de un conflicto al registrar un usuario' do
    stub_request(:post, "#{api_url}/usuarios").to_return(status: 409, body: '<html>Conflict</html>')

    expect { conector_api.registrar(141_733_544, 'juan@mail.com') }.to raise_error(ErrorDeApi)
  end

  it 'issue-41-json: rechaza el HTML de un 404 al consultar información' do
    stub_request(:get, "#{api_url}/contenidos/informacion")
      .with(query: { titulo: 'Matrix', telegram_id: '141733544' })
      .to_return(status: 404, body: '<html>Not Found</html>')

    expect { conector_api.informacion_de_contenido(141_733_544, 'Matrix') }.to raise_error(ErrorDeApi)
  end

  it 'issue-41-json: rechaza una confirmación de pendiente sin el objeto JSON' do
    stub_request(:patch, "#{api_url}/calificaciones/pendientes/1").to_return(status: 200, body: '[]')

    expect { conector_api.marcar_calificacion_preguntada(1) }.to raise_error(ErrorDeApi)
  end

  it 'indica que la cuenta no esta registrada si la API no devuelve usuarios' do
    stub_request(:get, usuario_url).to_return(status: 200, body: '[]')

    expect(conector_api.registrado?(141_733_544)).to be false
  end

  it 'indica que la cuenta esta registrada si la API devuelve su usuario' do
    stub_request(:get, usuario_url).to_return(status: 200, body: [{ telegram_id: 141_733_544, email: 'user@example.com' }].to_json)

    expect(conector_api.registrado?(141_733_544)).to be true
  end

  it 'no confunde un error de la API con una cuenta nueva' do
    stub_request(:get, usuario_url).to_return(status: 500)

    expect { conector_api.registrado?(141_733_544) }
      .to raise_error(ErrorDeApi, 'La API respondió HTTP 500 al consultar la cuenta')
  end

  it 'loguea cada consulta a la API con el código de respuesta' do
    logger = instance_double(SemanticLogger::Logger)
    stub_request(:get, usuario_url).to_return(status: 200, body: '[]')

    expect(logger).to receive(:info).with("GET #{usuario_url}: HTTP 200")

    described_class.new(api_url, logger:).registrado?(141_733_544)
  end

  it 'registra la cuenta enviando a la API su id de Telegram y su mail' do
    stub_request(:post, "#{api_url}/usuarios").to_return(status: 201, body: { id: 1, telegram_id: 141_733_544, email: 'juan@mail.com' }.to_json)

    conector_api.registrar(141_733_544, 'juan@mail.com')

    expect(a_request(:post, "#{api_url}/usuarios")
      .with(body: { telegram_id: 141_733_544, email: 'juan@mail.com' }.to_json)).to have_been_made
  end

  it 'loguea cada registro en la API con el código de respuesta' do
    logger = instance_double(SemanticLogger::Logger)
    stub_request(:post, "#{api_url}/usuarios").to_return(status: 201, body: { id: 1, telegram_id: 141_733_544, email: 'juan@mail.com' }.to_json)

    expect(logger).to receive(:info).with("POST #{api_url}/usuarios: HTTP 201")

    described_class.new(api_url, logger:).registrar(141_733_544, 'juan@mail.com')
  end

  it 'lanza un error si la API no registra la cuenta' do
    stub_request(:post, "#{api_url}/usuarios").to_return(status: 500)

    expect { conector_api.registrar(141_733_544, 'juan@mail.com') }
      .to raise_error(ErrorDeApi, 'La API respondió HTTP 500 al registrar la cuenta')
  end

  it 'lanza CuentaYaRegistradaError si la API responde que la cuenta ya está registrada' do
    stub_request(:post, "#{api_url}/usuarios").to_return(status: 409, body: { error: 'La cuenta de Telegram ya está registrada' }.to_json)

    expect { conector_api.registrar(141_733_544, 'otro@mail.com') }.to raise_error(CuentaYaRegistradaError)
  end

  it 'pide a la API las novedades semanales de la cuenta' do
    stub_request(:get, "#{api_url}/novedades/semanales")
      .with(query: { telegram_id: '141733544' })
      .to_return(status: 200, body: [{ titulo: 'Matrix', generos: ['Acción'], capitulos_nuevos: false, temporada: nil }].to_json)

    expect(conector_api.novedades_semanales(141_733_544))
      .to eq [{ 'titulo' => 'Matrix', 'generos' => ['Acción'], 'capitulos_nuevos' => false, 'temporada' => nil }]
  end

  it 'lanza UsuarioNoRegistradoError si la API responde que la cuenta no está registrada' do
    stub_request(:get, "#{api_url}/novedades/semanales")
      .with(query: { telegram_id: '141733544' }).to_return(status: 403)

    expect { conector_api.novedades_semanales(141_733_544) }.to raise_error(UsuarioNoRegistradoError)
  end

  it 'lanza MailInvalidoError si la API responde que el mail es inválido' do
    stub_request(:post, "#{api_url}/usuarios").to_return(status: 400)

    expect { conector_api.registrar(141_733_544, 'juan@') }.to raise_error(MailInvalidoError)
  end

  it 'lanza MailYaRegistradoError si la API responde que el mail ya está registrado' do
    stub_request(:post, "#{api_url}/usuarios").to_return(status: 409, body: { error: 'El mail ya está registrado' }.to_json)

    expect { conector_api.registrar(141_733_544, 'juan@mail.com') }.to raise_error(MailYaRegistradoError)
  end

  it 'pide a la API las calificaciones pendientes' do
    pendientes = [{ id: 1, telegram_id: 141_733_544, imdb_id: 'tt0133093', titulo: 'Matrix' }]
    stub_request(:get, "#{api_url}/calificaciones/pendientes").to_return(status: 200, body: pendientes.to_json)

    expect(conector_api.calificaciones_pendientes)
      .to eq [{ 'id' => 1, 'telegram_id' => 141_733_544, 'imdb_id' => 'tt0133093', 'titulo' => 'Matrix' }]
  end

  it 'loguea el pedido de calificaciones pendientes con el código de respuesta' do
    logger = instance_double(SemanticLogger::Logger)
    stub_request(:get, "#{api_url}/calificaciones/pendientes").to_return(status: 200, body: '[]')

    expect(logger).to receive(:info).with("GET #{api_url}/calificaciones/pendientes: HTTP 200")

    described_class.new(api_url, logger:).calificaciones_pendientes
  end

  it 'lanza ErrorDeApi si la API no da las calificaciones pendientes' do
    stub_request(:get, "#{api_url}/calificaciones/pendientes").to_return(status: 500)

    expect { conector_api.calificaciones_pendientes }
      .to raise_error(ErrorDeApi, 'La API respondió HTTP 500 al pedir las calificaciones pendientes')
  end

  it 'avisa a la API que preguntó la calificación pendiente' do
    aviso = stub_request(:patch, "#{api_url}/calificaciones/pendientes/1")
            .with(body: { preguntada: true }.to_json, headers: { 'Content-Type' => 'application/json' })
            .to_return(status: 200, body: { id: 1, telegram_id: 141_733_544, imdb_id: 'tt0133093', titulo: 'Matrix' }.to_json)

    conector_api.marcar_calificacion_preguntada(1)

    expect(aviso).to have_been_requested
  end

  it 'loguea el aviso de calificación preguntada con el código de respuesta' do
    logger = instance_double(SemanticLogger::Logger)
    stub_request(:patch, "#{api_url}/calificaciones/pendientes/1").to_return(status: 200, body: { id: 1, telegram_id: 141_733_544, imdb_id: 'tt0133093', titulo: 'Matrix' }.to_json)

    expect(logger).to receive(:info).with("PATCH #{api_url}/calificaciones/pendientes/1: HTTP 200")

    described_class.new(api_url, logger:).marcar_calificacion_preguntada(1)
  end

  it 'lanza ErrorDeApi si la API no acepta el aviso de calificación preguntada' do
    stub_request(:patch, "#{api_url}/calificaciones/pendientes/1").to_return(status: 404)

    expect { conector_api.marcar_calificacion_preguntada(1) }
      .to raise_error(ErrorDeApi, 'La API respondió HTTP 404 al marcar como preguntada la calificación pendiente')
  end

  it 'registra en la API la calificación y devuelve lo que la API registró' do
    respuesta = { telegram_id: 141_733_544, imdb_id: 'tt0133093', puntaje: 4, titulo: 'Matrix' }
    stub_request(:post, "#{api_url}/calificaciones")
      .with(body: { telegram_id: 141_733_544, imdb_id: 'tt0133093', puntaje: 4 }.to_json, headers: { 'Content-Type' => 'application/json' })
      .to_return(status: 201, body: respuesta.to_json)

    expect(conector_api.calificar(141_733_544, 'tt0133093', 4))
      .to eq('telegram_id' => 141_733_544, 'imdb_id' => 'tt0133093', 'puntaje' => 4, 'titulo' => 'Matrix')
  end

  it 'loguea el registro de la calificación con el código de respuesta' do
    logger = instance_double(SemanticLogger::Logger)
    stub_request(:post, "#{api_url}/calificaciones").to_return(status: 201, body: '{}')

    expect(logger).to receive(:info).with("POST #{api_url}/calificaciones: HTTP 201")

    described_class.new(api_url, logger:).calificar(141_733_544, 'tt0133093', 4)
  end

  it 'lanza ErrorDeApi si la API no registra la calificación' do
    stub_request(:post, "#{api_url}/calificaciones").to_return(status: 500)

    expect { conector_api.calificar(141_733_544, 'tt0133093', 4) }
      .to raise_error(ErrorDeApi, 'La API respondió HTTP 500 al registrar la calificación')
  end

  it 'avisa que la película ya fue calificada si la API responde 409 al calificar' do
    stub_request(:post, "#{api_url}/calificaciones").to_return(status: 409, body: { error: 'El contenido ya fue calificado' }.to_json)

    expect { conector_api.calificar(141_733_544, 'tt0133093', 2) }.to raise_error(ContenidoYaCalificadoError)
  end

  it 'pide a la API la recomendación de un género para la cuenta' do
    stub_request(:get, "#{api_url}/recomendaciones").with(query: { telegram_id: '141733544', genero: 'Acción' }).to_return(status: 200, body: [{ titulo: 'Matrix', generos: ['Acción'] }].to_json)

    expect(conector_api.recomendaciones(141_733_544, 'Acción')).to eq [{ 'titulo' => 'Matrix', 'generos' => ['Acción'] }]
  end

  it 'pide una recomendación cruzada enviando solo el telegram_id y sin género' do
    stub_request(:get, "#{api_url}/recomendaciones")
      .with(query: { telegram_id: '141733544' })
      .to_return(status: 200, body: [{ titulo: 'Matrix', generos: ['Acción'] }].to_json)

    expect(conector_api.recomendaciones(141_733_544, nil)).to eq [{ 'titulo' => 'Matrix', 'generos' => ['Acción'] }]
  end

  it 'lanza GeneroNoConfiguradoError si la API responde que el género no está configurado' do
    stub_request(:get, "#{api_url}/recomendaciones").with(query: { telegram_id: '141733544', genero: 'Comedia' }).to_return(status: 400)

    expect { conector_api.recomendaciones(141_733_544, 'Comedia') }.to raise_error(GeneroNoConfiguradoError)
  end

  it 'lanza UsuarioNoRegistradoError si la API responde que la cuenta no está registrada al pedir una recomendación' do
    stub_request(:get, "#{api_url}/recomendaciones").with(query: { telegram_id: '141733544', genero: 'Acción' }).to_return(status: 403)

    expect { conector_api.recomendaciones(141_733_544, 'Acción') }.to raise_error(UsuarioNoRegistradoError)
  end

  it 'lanza ErrorDeApi si la API falla al pedir una recomendación' do
    stub_request(:get, "#{api_url}/recomendaciones").with(query: { telegram_id: '141733544', genero: 'Acción' }).to_return(status: 500)

    expect { conector_api.recomendaciones(141_733_544, 'Acción') }.to raise_error(ErrorDeApi, 'La API respondió HTTP 500 al pedir una recomendación')
  end

  it 'pide a la API la información de un contenido por su título para la cuenta' do
    informacion = { titulo: 'The Matrix', anio: '1999', director: 'Lana Wachowski, Lilly Wachowski', actores: 'Keanu Reeves, Laurence Fishburne, Carrie-Anne Moss',
                    sinopsis: 'A hacker discovers that the world he lives in is a simulation.', puntaje_imdb: '8.7' }
    stub_request(:get, "#{api_url}/contenidos/informacion").with(query: { titulo: 'Matrix', telegram_id: '141733544' }).to_return(status: 200, body: informacion.to_json)

    expect(conector_api.informacion_de_contenido(141_733_544, 'Matrix')).to eq informacion.transform_keys(&:to_s)
  end

  it 'devuelve la URL del póster que manda la API con la información' do
    informacion = { titulo: 'The Matrix', anio: '1999', poster: 'https://posters.test/matrix.jpg' }
    stub_request(:get, "#{api_url}/contenidos/informacion").with(query: { titulo: 'Matrix', telegram_id: '141733544' }).to_return(status: 200, body: informacion.to_json)

    expect(conector_api.informacion_de_contenido(141_733_544, 'Matrix')['poster']).to eq 'https://posters.test/matrix.jpg'
  end

  it 'loguea el pedido de información con el código de respuesta' do
    logger = instance_double(SemanticLogger::Logger)
    stub_request(:get, "#{api_url}/contenidos/informacion").with(query: { titulo: 'Matrix', telegram_id: '141733544' }).to_return(status: 200, body: '{}')

    expect(logger).to receive(:info).with("GET #{api_url}/contenidos/informacion: HTTP 200")

    described_class.new(api_url, logger:).informacion_de_contenido(141_733_544, 'Matrix')
  end

  it 'lanza UsuarioNoRegistradoError si la cuenta no está registrada al pedir información' do
    stub_request(:get, "#{api_url}/contenidos/informacion").with(query: { titulo: 'Matrix', telegram_id: '141733544' }).to_return(status: 403)

    expect { conector_api.informacion_de_contenido(141_733_544, 'Matrix') }.to raise_error(UsuarioNoRegistradoError)
  end

  it 'lanza ContenidoInexistenteError si no hay un contenido con ese título' do
    stub_request(:get, "#{api_url}/contenidos/informacion").with(query: { titulo: 'Gladiator', telegram_id: '141733544' })
                                                           .to_return(status: 404, body: { error: 'El contenido no existe' }.to_json)

    expect { conector_api.informacion_de_contenido(141_733_544, 'Gladiator') }.to raise_error(ContenidoInexistenteError)
  end

  it 'lanza ErrorDeApi si la API falla al pedir información' do
    stub_request(:get, "#{api_url}/contenidos/informacion").with(query: { titulo: 'Matrix', telegram_id: '141733544' }).to_return(status: 503)

    expect { conector_api.informacion_de_contenido(141_733_544, 'Matrix') }.to raise_error(ErrorDeApi, 'La API respondió HTTP 503 al pedir información')
  end

  it 'lanza InformacionNoEncontradaError si la API no encontró información del contenido' do
    stub_request(:get, "#{api_url}/contenidos/informacion").with(query: { titulo: 'Matrix', telegram_id: '141733544' })
                                                           .to_return(status: 404, body: { error: 'No hay información del contenido' }.to_json)

    expect { conector_api.informacion_de_contenido(141_733_544, 'Matrix') }.to raise_error(InformacionNoEncontradaError)
  end

  it 'devuelve las opciones si hay varios contenidos con el título pedido' do
    opciones = [{ imdb_id: 'tt0054215', tipo: 'pelicula', titulo: 'Psicosis', anio: 1960 }, { imdb_id: 'tt0155975', tipo: 'pelicula', titulo: 'Psicosis', anio: 1998 }]
    stub_request(:get, "#{api_url}/contenidos/informacion").with(query: { titulo: 'Psicosis', telegram_id: '141733544' }).to_return(status: 300, body: opciones.to_json)

    expect(conector_api.informacion_de_contenido(141_733_544, 'Psicosis')).to eq OpcionesDeContenido.new(opciones: JSON.parse(opciones.to_json))
  end

  it 'pide a la API la información del contenido elegido' do
    informacion = { titulo: 'Psycho', anio: '1960', director: 'Alfred Hitchcock', actores: 'Anthony Perkins, Janet Leigh', sinopsis: 'A secretary embezzles money.', puntaje_imdb: '8.5' }
    stub_request(:get, "#{api_url}/contenidos/tt0054215/informacion").with(query: { telegram_id: '141733544' }).to_return(status: 200, body: informacion.to_json)

    expect(conector_api.informacion_de_contenido_elegido(141_733_544, 'tt0054215')).to eq JSON.parse(informacion.to_json)
  end

  it 'loguea el pedido de información del contenido elegido con el código de respuesta' do
    logger = instance_double(SemanticLogger::Logger)
    stub_request(:get, "#{api_url}/contenidos/tt0054215/informacion").with(query: { telegram_id: '141733544' }).to_return(status: 200, body: '{}')

    expect(logger).to receive(:info).with("GET #{api_url}/contenidos/tt0054215/informacion: HTTP 200")

    described_class.new(api_url, logger:).informacion_de_contenido_elegido(141_733_544, 'tt0054215')
  end

  it 'lanza UsuarioNoRegistradoError si la cuenta no está registrada al pedir el contenido elegido' do
    stub_request(:get, "#{api_url}/contenidos/tt0054215/informacion").with(query: { telegram_id: '141733544' }).to_return(status: 403)

    expect { conector_api.informacion_de_contenido_elegido(141_733_544, 'tt0054215') }.to raise_error(UsuarioNoRegistradoError)
  end

  it 'lanza InformacionNoEncontradaError si la API no encontró información del contenido elegido' do
    stub_request(:get, "#{api_url}/contenidos/tt0054215/informacion").with(query: { telegram_id: '141733544' })
                                                                     .to_return(status: 404, body: { error: 'No hay información del contenido' }.to_json)

    expect { conector_api.informacion_de_contenido_elegido(141_733_544, 'tt0054215') }.to raise_error(InformacionNoEncontradaError)
  end

  it 'lanza ErrorDeApi si la API falla al pedir el contenido elegido' do
    stub_request(:get, "#{api_url}/contenidos/tt0054215/informacion").with(query: { telegram_id: '141733544' }).to_return(status: 503)

    expect { conector_api.informacion_de_contenido_elegido(141_733_544, 'tt0054215') }.to raise_error(ErrorDeApi, 'La API respondió HTTP 503 al pedir información')
  end

  it 'pide a la API la lista para ver de la cuenta' do
    lista = [{ imdb_id: 'tt0133093', tipo: 'pelicula', titulo: 'Matrix', anio: 1999 }]
    stub_request(:get, "#{api_url}/lista-para-ver").with(query: { telegram_id: '141733544' }).to_return(status: 200, body: lista.to_json)

    expect(conector_api.lista_para_ver(141_733_544)).to eq [{ 'imdb_id' => 'tt0133093', 'tipo' => 'pelicula', 'titulo' => 'Matrix', 'anio' => 1999 }]
  end

  it 'loguea el pedido de la lista para ver con el código de respuesta' do
    logger = instance_double(SemanticLogger::Logger)
    stub_request(:get, "#{api_url}/lista-para-ver").with(query: { telegram_id: '141733544' }).to_return(status: 200, body: '[]')

    expect(logger).to receive(:info).with("GET #{api_url}/lista-para-ver: HTTP 200")

    described_class.new(api_url, logger:).lista_para_ver(141_733_544)
  end

  it 'lanza UsuarioNoRegistradoError si la API responde que la cuenta no está registrada al pedir la lista para ver' do
    stub_request(:get, "#{api_url}/lista-para-ver").with(query: { telegram_id: '141733544' }).to_return(status: 403)

    expect { conector_api.lista_para_ver(141_733_544) }.to raise_error(UsuarioNoRegistradoError)
  end

  it 'lanza ErrorDeApi si la API falla al pedir la lista para ver' do
    stub_request(:get, "#{api_url}/lista-para-ver").with(query: { telegram_id: '141733544' }).to_return(status: 500)

    expect { conector_api.lista_para_ver(141_733_544) }.to raise_error(ErrorDeApi, 'La API respondió HTTP 500 al pedir la lista para ver')
  end

  it 'pide a la API agregar a la lista para ver el contenido con el título pedido' do
    respuesta = { agregados: [{ imdb_id: 'tt5753856', tipo: 'serie', titulo: 'Dark', anio: 2017 }], ya_en_la_lista: [] }
    stub_request(:post, "#{api_url}/lista-para-ver").with(body: { telegram_id: 141_733_544, titulo: 'Dark' }.to_json)
                                                    .to_return(status: 201, body: respuesta.to_json)

    expect(conector_api.agregar_a_lista_por_titulo(141_733_544, 'Dark'))
      .to eq('agregados' => [{ 'imdb_id' => 'tt5753856', 'tipo' => 'serie', 'titulo' => 'Dark', 'anio' => 2017 }], 'ya_en_la_lista' => [])
  end

  it 'loguea el pedido de agregar a la lista para ver con el código de respuesta' do
    logger = instance_double(SemanticLogger::Logger)
    stub_request(:post, "#{api_url}/lista-para-ver").to_return(status: 201, body: { agregados: [], ya_en_la_lista: [] }.to_json)

    expect(logger).to receive(:info).with("POST #{api_url}/lista-para-ver: HTTP 201")

    described_class.new(api_url, logger:).agregar_a_lista_por_titulo(141_733_544, 'Dark')
  end

  it 'devuelve las opciones cuando hay varios contenidos con el título que se pide agregar a la lista' do
    opciones = [{ imdb_id: 'tt0054215', tipo: 'pelicula', titulo: 'Psicosis', anio: 1960 }, { imdb_id: 'tt0155975', tipo: 'pelicula', titulo: 'Psicosis', anio: 1998 }]
    stub_request(:post, "#{api_url}/lista-para-ver").to_return(status: 300, body: opciones.to_json)

    expect(conector_api.agregar_a_lista_por_titulo(141_733_544, 'Psicosis')).to eq OpcionesDeContenido.new(opciones: JSON.parse(opciones.to_json))
  end

  it 'lanza ContenidoInexistenteError si el título que se pide agregar a la lista no está en el catálogo' do
    stub_request(:post, "#{api_url}/lista-para-ver").to_return(status: 404, body: { error: 'El contenido no existe' }.to_json)

    expect { conector_api.agregar_a_lista_por_titulo(141_733_544, 'Gladiator') }.to raise_error(ContenidoInexistenteError)
  end

  it 'lanza ContenidoYaEnListaError si el contenido que se pide agregar ya está en la lista' do
    stub_request(:post, "#{api_url}/lista-para-ver").to_return(status: 409, body: { error: 'El contenido ya está en la lista para ver' }.to_json)

    expect { conector_api.agregar_a_lista_por_titulo(141_733_544, 'Dark') }.to raise_error(ContenidoYaEnListaError)
  end

  it 'lanza UsuarioNoRegistradoError si la cuenta que pide agregar a la lista no está registrada' do
    stub_request(:post, "#{api_url}/lista-para-ver").to_return(status: 403, body: { error: 'La cuenta de Telegram no está registrada' }.to_json)

    expect { conector_api.agregar_a_lista_por_titulo(141_733_544, 'Dark') }.to raise_error(UsuarioNoRegistradoError)
  end

  it 'lanza ErrorDeApi si la API falla al pedir agregar a la lista' do
    stub_request(:post, "#{api_url}/lista-para-ver").to_return(status: 500)

    expect { conector_api.agregar_a_lista_por_titulo(141_733_544, 'Dark') }.to raise_error(ErrorDeApi, 'La API respondió HTTP 500 al agregar a la lista para ver')
  end

  it 'recibe de la API los capítulos nuevos de una temporada como novedad' do
    stub_request(:get, "#{api_url}/novedades/semanales")
      .with(query: { telegram_id: '141733544' })
      .to_return(status: 200, body: [{ titulo: 'Dark', generos: ['Ciencia ficción'], capitulos_nuevos: true, temporada: 2 }].to_json)

    expect(conector_api.novedades_semanales(141_733_544))
      .to eq [{ 'titulo' => 'Dark', 'generos' => ['Ciencia ficción'], 'capitulos_nuevos' => true, 'temporada' => 2 }]
  end

  it 'pide a la API agregar a la lista para ver los contenidos elegidos' do
    respuesta = { agregados: [{ imdb_id: 'tt0054215', tipo: 'pelicula', titulo: 'Psicosis', anio: 1960 }], ya_en_la_lista: [] }
    stub_request(:post, "#{api_url}/lista-para-ver").with(body: { telegram_id: 141_733_544, imdb_ids: ['tt0054215'] }.to_json)
                                                    .to_return(status: 201, body: respuesta.to_json)

    expect(conector_api.agregar_a_lista_elegidos(141_733_544, ['tt0054215']))
      .to eq('agregados' => [{ 'imdb_id' => 'tt0054215', 'tipo' => 'pelicula', 'titulo' => 'Psicosis', 'anio' => 1960 }], 'ya_en_la_lista' => [])
  end

  it 'pide a la API quitar de la lista para ver el contenido con el título pedido' do
    quitado = { imdb_id: 'tt0133093', tipo: 'pelicula', titulo: 'Matrix', anio: 1999 }
    stub_request(:delete, "#{api_url}/lista-para-ver").with(query: { telegram_id: '141733544', titulo: 'Matrix' })
                                                      .to_return(status: 200, body: quitado.to_json)

    expect(conector_api.quitar_de_lista_por_titulo(141_733_544, 'Matrix'))
      .to eq('imdb_id' => 'tt0133093', 'tipo' => 'pelicula', 'titulo' => 'Matrix', 'anio' => 1999)
  end

  it 'lanza ErrorDeApi si la API falla al pedir quitar de la lista' do
    stub_request(:delete, "#{api_url}/lista-para-ver").with(query: { telegram_id: '141733544', titulo: 'Matrix' }).to_return(status: 500)

    expect { conector_api.quitar_de_lista_por_titulo(141_733_544, 'Matrix') }.to raise_error(ErrorDeApi, 'La API respondió HTTP 500 al quitar de la lista para ver')
  end

  it 'lanza ContenidoNoEstaEnListaError si el contenido que se pide quitar no está en la lista' do
    stub_request(:delete, "#{api_url}/lista-para-ver").with(query: { telegram_id: '141733544', titulo: 'Matrix' })
                                                      .to_return(status: 404, body: { error: 'El contenido no está en la lista para ver' }.to_json)

    expect { conector_api.quitar_de_lista_por_titulo(141_733_544, 'Matrix') }.to raise_error(ContenidoNoEstaEnListaError)
  end

  it 'lanza UsuarioNoRegistradoError si la cuenta que pide quitar de la lista no está registrada' do
    stub_request(:delete, "#{api_url}/lista-para-ver").with(query: { telegram_id: '141733544', titulo: 'Matrix' })
                                                      .to_return(status: 403, body: { error: 'La cuenta de Telegram no está registrada' }.to_json)

    expect { conector_api.quitar_de_lista_por_titulo(141_733_544, 'Matrix') }.to raise_error(UsuarioNoRegistradoError)
  end

  it 'devuelve las opciones cuando hay varios contenidos en la lista con el título que se pide quitar' do
    opciones = [{ imdb_id: 'tt0054215', tipo: 'pelicula', titulo: 'Psicosis', anio: 1960 }, { imdb_id: 'tt0155975', tipo: 'pelicula', titulo: 'Psicosis', anio: 1998 }]
    stub_request(:delete, "#{api_url}/lista-para-ver").with(query: { telegram_id: '141733544', titulo: 'Psicosis' }).to_return(status: 300, body: opciones.to_json)

    expect(conector_api.quitar_de_lista_por_titulo(141_733_544, 'Psicosis')).to eq OpcionesDeContenido.new(opciones: JSON.parse(opciones.to_json))
  end

  it 'pide a la API quitar de la lista para ver el contenido elegido' do
    quitado = { imdb_id: 'tt0054215', tipo: 'pelicula', titulo: 'Psicosis', anio: 1960 }
    stub_request(:delete, "#{api_url}/lista-para-ver/tt0054215").with(query: { telegram_id: '141733544' }).to_return(status: 200, body: quitado.to_json)

    expect(conector_api.quitar_de_lista_elegido(141_733_544, 'tt0054215'))
      .to eq('imdb_id' => 'tt0054215', 'tipo' => 'pelicula', 'titulo' => 'Psicosis', 'anio' => 1960)
  end
end
