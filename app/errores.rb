class CuentaYaRegistradaError < StandardError
end

class ErrorDeApi < StandardError
end

class UsuarioNoRegistradoError < StandardError
end

class MailInvalidoError < StandardError
end

class MailYaRegistradoError < StandardError
end

class ErrorDeClasificador < StandardError
end

class PreguntaFallidaError < StandardError
end

class ContenidoYaCalificadoError < ErrorDeApi
end

class GeneroNoConfiguradoError < StandardError
end

class ContenidoInexistenteError < StandardError
end

class ErrorDeTraduccion < StandardError
end

class InformacionNoEncontradaError < StandardError
end

class ContenidoYaEnListaError < StandardError
end

class ContenidoNoEstaEnListaError < StandardError
end
