require 'spec_helper'
require_relative '../app/fiu_flix'
require_relative '../app/conector_api'
require_relative '../app/clasificador_groq'
require_relative '../app/traductor_groq'

describe FiuFlix do
  it 'pide el mail a una cuenta no registrada' do
    conector_api = instance_double(ConectorApi)
    allow(conector_api).to receive(:registrado?).with(141_733_544).and_return(false)

    expect(described_class.new(conector_api).necesita_mail?(141_733_544)).to be true
  end

  it 'registra en la API la cuenta con su mail' do
    conector_api = instance_double(ConectorApi)
    expect(conector_api).to receive(:registrar).with(141_733_544, 'juan@mail.com')

    described_class.new(conector_api).registrar(141_733_544, 'juan@mail.com')
  end

  it 'devuelve true si la API registra la cuenta' do
    conector_api = instance_double(ConectorApi)
    allow(conector_api).to receive(:registrar)

    expect(described_class.new(conector_api).registrar(141_733_544, 'juan@mail.com')).to be true
  end

  it 'devuelve false si la API no registra la cuenta' do
    conector_api = instance_double(ConectorApi)
    allow(conector_api).to receive(:registrar).and_raise(ErrorDeApi)

    expect(described_class.new(conector_api).registrar(141_733_544, 'juan@mail.com')).to be false
  end

  it 'deja pasar el error de cuenta ya registrada' do
    conector_api = instance_double(ConectorApi)
    allow(conector_api).to receive(:registrar).and_raise(CuentaYaRegistradaError)

    expect { described_class.new(conector_api).registrar(141_733_544, 'otro@mail.com') }
      .to raise_error(CuentaYaRegistradaError)
  end

  it 'deja pasar el error de mail invalido' do
    conector_api = instance_double(ConectorApi)
    allow(conector_api).to receive(:registrar).and_raise(MailInvalidoError)

    expect { described_class.new(conector_api).registrar(141_733_544, 'juan@') }
      .to raise_error(MailInvalidoError)
  end

  it 'pide a la API las novedades semanales de la cuenta' do
    novedades = [{ 'titulo' => 'Matrix', 'generos' => ['Acción'] }]
    conector_api = instance_double(ConectorApi)
    allow(conector_api).to receive(:novedades_semanales).with(141_733_544).and_return(novedades)

    expect(described_class.new(conector_api).novedades_semanales(141_733_544)).to eq novedades
  end

  it 'interpreta el pedido del usuario con el clasificador' do
    clasificador = instance_double(ClasificadorGroq)
    allow(clasificador).to receive(:pedido).with('¿qué hay de nuevo esta semana?').and_return(Pedido.new(:novedades_semanales))
    fiu_flix = described_class.new(instance_double(ConectorApi), clasificador:)

    expect(fiu_flix.interpretar('¿qué hay de nuevo esta semana?')).to eq Pedido.new(:novedades_semanales)
  end

  it 'le pasa cada calificación pendiente de la API para que la pregunte' do
    pendiente = { 'id' => 1, 'telegram_id' => 141_733_544, 'imdb_id' => 'tt0133093', 'titulo' => 'Matrix' }
    conector_api = instance_double(ConectorApi)
    allow(conector_api).to receive(:calificaciones_pendientes).and_return([pendiente])
    allow(conector_api).to receive(:marcar_calificacion_preguntada)

    expect { |preguntar| described_class.new(conector_api).preguntar_calificaciones_pendientes(&preguntar) }
      .to yield_successive_args(pendiente)
  end

  it 'avisa a la API que preguntó cada calificación pendiente' do
    pendiente = { 'id' => 1, 'telegram_id' => 141_733_544, 'imdb_id' => 'tt0133093', 'titulo' => 'Matrix' }
    conector_api = instance_double(ConectorApi)
    allow(conector_api).to receive(:calificaciones_pendientes).and_return([pendiente])

    expect(conector_api).to receive(:marcar_calificacion_preguntada).with(1)

    described_class.new(conector_api).preguntar_calificaciones_pendientes { |_pendiente| nil }
  end

  it 'no avisa a la API si falla la pregunta' do
    pendiente = { 'id' => 1, 'telegram_id' => 141_733_544, 'imdb_id' => 'tt0133093', 'titulo' => 'Matrix' }
    conector_api = instance_double(ConectorApi)
    allow(conector_api).to receive(:calificaciones_pendientes).and_return([pendiente])
    pregunta_que_falla = proc { raise StandardError, 'falló el envío de la pregunta' }

    expect(conector_api).not_to receive(:marcar_calificacion_preguntada)

    expect { described_class.new(conector_api).preguntar_calificaciones_pendientes(&pregunta_que_falla) }
      .to raise_error(StandardError, 'falló el envío de la pregunta')
  end

  it 'sigue con la siguiente pendiente si falla la pregunta de una' do
    matrix = { 'id' => 1, 'telegram_id' => 141_733_544, 'imdb_id' => 'tt0133093', 'titulo' => 'Matrix' }
    duro_de_matar = { 'id' => 2, 'telegram_id' => 141_733_544, 'imdb_id' => 'tt0095016', 'titulo' => 'Duro de matar' }
    conector_api = instance_double(ConectorApi)
    allow(conector_api).to receive(:calificaciones_pendientes).and_return([matrix, duro_de_matar])
    preguntar = proc { |pendiente| raise PreguntaFallidaError if pendiente['titulo'] == 'Matrix' }

    expect(conector_api).to receive(:marcar_calificacion_preguntada).with(2)

    described_class.new(conector_api).preguntar_calificaciones_pendientes(&preguntar)
  end

  it 'registra en la API la calificación que eligió el usuario' do
    conector_api = instance_double(ConectorApi)
    calificacion = { 'imdb_id' => 'tt0133093', 'puntaje' => 4, 'titulo' => 'Matrix' }
    allow(conector_api).to receive(:calificar).with(141_733_544, 'tt0133093', 4).and_return(calificacion)

    expect(described_class.new(conector_api).calificar(141_733_544, 'tt0133093', 4)).to eq calificacion
  end

  it 'pide a la API la recomendación de un género para la cuenta' do
    conector_api = instance_double(ConectorApi)
    recomendados = [{ 'titulo' => 'Matrix', 'generos' => ['Acción'] }]
    allow(conector_api).to receive(:recomendaciones).with(141_733_544, 'Acción').and_return(recomendados)

    expect(described_class.new(conector_api).recomendacion(141_733_544, 'Acción')).to eq recomendados
  end

  it 'pide a la API la información de un contenido por su título para la cuenta' do
    conector_api = instance_double(ConectorApi)
    informacion = { 'titulo' => 'The Matrix', 'anio' => '1999' }
    allow(conector_api).to receive(:informacion_de_contenido).with(141_733_544, 'Matrix').and_return(informacion)

    expect(described_class.new(conector_api).informacion_de_contenido(141_733_544, 'Matrix')).to eq informacion
  end

  it 'traduce la sinopsis de la información de un contenido' do
    conector_api = instance_double(ConectorApi)
    traductor = instance_double(TraductorGroq)
    allow(conector_api).to receive(:informacion_de_contenido).with(141_733_544, 'Matrix').and_return({ 'titulo' => 'The Matrix', 'sinopsis' => 'A hacker.' })
    allow(traductor).to receive(:traducir).with('A hacker.').and_return('Un hacker.')

    informacion = described_class.new(conector_api, traductor:).informacion_de_contenido(141_733_544, 'Matrix')

    expect(informacion).to eq({ 'titulo' => 'The Matrix', 'sinopsis' => 'Un hacker.' })
  end

  it 'deja la sinopsis como viene si no se puede traducir' do
    conector_api = instance_double(ConectorApi, informacion_de_contenido: { 'titulo' => 'The Matrix', 'sinopsis' => 'A hacker.' })
    traductor = instance_double(TraductorGroq)
    allow(traductor).to receive(:traducir).and_raise(ErrorDeTraduccion, 'Groq respondió HTTP 500 al traducir')

    informacion = described_class.new(conector_api, traductor:).informacion_de_contenido(141_733_544, 'Matrix')

    expect(informacion).to eq({ 'titulo' => 'The Matrix', 'sinopsis' => 'A hacker.' })
  end

  it 'devuelve las opciones sin traducir cuando hay varios contenidos con el título pedido' do
    opciones = OpcionesDeContenido.new(opciones: [{ 'imdb_id' => 'tt0054215', 'tipo' => 'pelicula', 'titulo' => 'Psicosis', 'anio' => 1960 }])
    conector_api = instance_double(ConectorApi, informacion_de_contenido: opciones)
    traductor = instance_double(TraductorGroq)

    expect(traductor).not_to receive(:traducir)

    expect(described_class.new(conector_api, traductor:).informacion_de_contenido(141_733_544, 'Psicosis')).to eq opciones
  end

  it 'traduce la sinopsis del contenido elegido' do
    conector_api = instance_double(ConectorApi, informacion_de_contenido_elegido: { 'titulo' => 'Psycho', 'sinopsis' => 'A secretary embezzles money.' })
    traductor = instance_double(TraductorGroq)
    allow(traductor).to receive(:traducir).with('A secretary embezzles money.').and_return('Una secretaria roba dinero.')

    expect(described_class.new(conector_api, traductor:).informacion_de_contenido_elegido(141_733_544, 'tt0054215'))
      .to eq('titulo' => 'Psycho', 'sinopsis' => 'Una secretaria roba dinero.')
  end

  it 'deja la sinopsis del contenido elegido como viene si no se puede traducir' do
    conector_api = instance_double(ConectorApi, informacion_de_contenido_elegido: { 'titulo' => 'Psycho', 'sinopsis' => 'A secretary embezzles money.' })
    traductor = instance_double(TraductorGroq)
    allow(traductor).to receive(:traducir).and_raise(ErrorDeTraduccion, 'Groq respondió HTTP 503 al traducir')

    expect(described_class.new(conector_api, traductor:).informacion_de_contenido_elegido(141_733_544, 'tt0054215'))
      .to eq('titulo' => 'Psycho', 'sinopsis' => 'A secretary embezzles money.')
  end

  it 'pide a la API la lista para ver de la cuenta' do
    conector_api = instance_double(ConectorApi)
    lista = [{ 'imdb_id' => 'tt0133093', 'tipo' => 'pelicula', 'titulo' => 'Matrix', 'anio' => 1999 }]
    allow(conector_api).to receive(:lista_para_ver).with(141_733_544).and_return(lista)

    expect(described_class.new(conector_api).lista_para_ver(141_733_544)).to eq lista
  end

  it 'pide a la API agregar a la lista para ver el contenido con el título pedido' do
    conector_api = instance_double(ConectorApi)
    respuesta = { 'agregados' => [{ 'imdb_id' => 'tt5753856', 'tipo' => 'serie', 'titulo' => 'Dark', 'anio' => 2017 }], 'ya_en_la_lista' => [] }
    allow(conector_api).to receive(:agregar_a_lista_por_titulo).with(141_733_544, 'Dark').and_return(respuesta)

    expect(described_class.new(conector_api).agregar_a_lista_por_titulo(141_733_544, 'Dark')).to eq respuesta
  end

  it 'pide a la API agregar a la lista para ver los contenidos elegidos' do
    conector_api = instance_double(ConectorApi)
    respuesta = { 'agregados' => [{ 'imdb_id' => 'tt0054215', 'tipo' => 'pelicula', 'titulo' => 'Psicosis', 'anio' => 1960 }], 'ya_en_la_lista' => [] }
    allow(conector_api).to receive(:agregar_a_lista_elegidos).with(141_733_544, ['tt0054215']).and_return(respuesta)

    expect(described_class.new(conector_api).agregar_a_lista_elegidos(141_733_544, ['tt0054215'])).to eq respuesta
  end

  it 'pide a la API quitar de la lista para ver el contenido con el título pedido' do
    conector_api = instance_double(ConectorApi)
    quitado = { 'imdb_id' => 'tt0133093', 'tipo' => 'pelicula', 'titulo' => 'Matrix', 'anio' => 1999 }
    allow(conector_api).to receive(:quitar_de_lista_por_titulo).with(141_733_544, 'Matrix').and_return(quitado)

    expect(described_class.new(conector_api).quitar_de_lista_por_titulo(141_733_544, 'Matrix')).to eq quitado
  end

  it 'pide a la API quitar de la lista para ver el contenido elegido' do
    conector_api = instance_double(ConectorApi)
    quitado = { 'imdb_id' => 'tt0054215', 'tipo' => 'pelicula', 'titulo' => 'Psicosis', 'anio' => 1960 }
    allow(conector_api).to receive(:quitar_de_lista_elegido).with(141_733_544, 'tt0054215').and_return(quitado)

    expect(described_class.new(conector_api).quitar_de_lista_elegido(141_733_544, 'tt0054215')).to eq quitado
  end
end
