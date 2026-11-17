// ForeverUI — mockups: botão que mostra/esconde os marcadores numerados (lembra a escolha).
(function () {
	var KEY = "foui-mockups-markers";
	var root = document.documentElement;
	var hidden = false;
	try { hidden = localStorage.getItem(KEY) === "off"; } catch (e) { /* sem armazenamento: padrão */ }

	function apply() {
		root.classList.toggle("hide-mk", hidden);
		var btn = document.getElementById("toggle-mk");
		if (btn) {
			btn.setAttribute("aria-pressed", String(!hidden));
			btn.textContent = hidden ? "Mostrar marcadores" : "Esconder marcadores";
		}
	}

	document.addEventListener("DOMContentLoaded", function () {
		var btn = document.getElementById("toggle-mk");
		if (btn) {
			btn.addEventListener("click", function () {
				hidden = !hidden;
				try { localStorage.setItem(KEY, hidden ? "off" : "on"); } catch (e) { /* ignora */ }
				apply();
			});
		}
		// dentro do índice (iframe): o link "Índice" vira inútil, esconde
		if (window.self !== window.top) {
			var crumb = document.querySelector(".page-head .crumb a");
			if (crumb) crumb.removeAttribute("href");
		}
		apply();
	});
	apply();
})();
