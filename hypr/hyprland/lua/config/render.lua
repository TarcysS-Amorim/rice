-- ========================================
--                  RENDER
-- ========================================

hl.config({
	render = {
		cm_enabled = false,
		-- 2 = agressivo: entrega o buffer do cliente direto pro display também
		-- quando ele não é o único na tela. É o que o modo gamer vai aproveitar
		-- depois de descarregar as superfícies do shell. Se der glitch em tela
		-- cheia, volte pra 1.
		direct_scanout = 2,
	},
})
