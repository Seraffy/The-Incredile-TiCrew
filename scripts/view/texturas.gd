class_name Texturas
extends RefCounted
## VIEW — carregamento de textura com proteção: se um arquivo faltar,
## entra uma textura de reserva gerada por código e o jogo abre mesmo
## assim (antes, preload de arquivo ausente quebrava o script inteiro).

static func ou_reserva(caminho: String, cor: Color, largura: int, altura: int) -> Texture2D:
	if ResourceLoader.exists(caminho):
		var tex := load(caminho) as Texture2D
		if tex:
			return tex
	push_warning("Textura não encontrada, usando reserva: " + caminho)
	# Reserva: retângulo colorido com borda, gerado por código
	var img := Image.create(largura, altura, false, Image.FORMAT_RGBA8)
	img.fill(cor)
	var borda := cor.darkened(0.35)
	var esp := maxi(2, largura / 24)
	img.fill_rect(Rect2i(0, 0, largura, esp), borda)
	img.fill_rect(Rect2i(0, altura - esp, largura, esp), borda)
	img.fill_rect(Rect2i(0, 0, esp, altura), borda)
	img.fill_rect(Rect2i(largura - esp, 0, esp, altura), borda)
	return ImageTexture.create_from_image(img)
