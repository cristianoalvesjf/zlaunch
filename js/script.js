// --- 1. CONTROLE DO MENU SUPERIOR ---
const btnMenu = document.getElementById('btn-menu');
const menuDropdown = document.getElementById('menu-dropdown');

btnMenu.onclick = (e) => {
    e.stopPropagation();
    menuDropdown.classList.toggle('menu-oculto');
    btnMenu.classList.toggle('ativo');
};

document.addEventListener('click', () => {
    menuDropdown.classList.add('menu-oculto');
    btnMenu.classList.remove('ativo');
});

// --- 2. PAPEL DE PAREDE ---
const inputWallpaper = document.getElementById('inputWallpaper');

document.getElementById('menu-wallpaper').onclick = () => {
    inputWallpaper.click();
};

window.addEventListener('DOMContentLoaded', () => {
    const salvo = localStorage.getItem('launcherWallpaper');
    if (salvo) document.body.style.backgroundImage = `url('${salvo}')`;
});

inputWallpaper.addEventListener('change', function() {
    const arquivo = this.files[0];
    if (!arquivo) return;
    const leitor = new FileReader();
    leitor.onload = function(e) {
        document.body.style.backgroundImage = `url('${e.target.result}')`;
        try {
            localStorage.setItem('launcherWallpaper', e.target.result);
        } catch (erro) {
            alert('Imagem muito pesada (acima de ~5MB) para salvar automaticamente.');
        }
    };
    leitor.readAsDataURL(arquivo);
});

// --- 3. RELÓGIO DIGITAL + BOTÃO ATUALIZAR ---
const elRelogio = document.getElementById('relogio-digital');
const btnAtualizarHora = document.getElementById('btn-atualizar-hora');

function atualizarRelogio() {
    const agora = new Date();
    const h = String(agora.getHours()).padStart(2, '0');
    const m = String(agora.getMinutes()).padStart(2, '0');
    const s = String(agora.getSeconds()).padStart(2, '0');
    elRelogio.textContent = `${h}:${m}:${s}`;
}

let intervaloRelogio = setInterval(atualizarRelogio, 1000);
atualizarRelogio();

btnAtualizarHora.onclick = () => {
    clearInterval(intervaloRelogio);
    atualizarRelogio();
    intervaloRelogio = setInterval(atualizarRelogio, 1000);
    btnAtualizarHora.classList.add('girando');
    setTimeout(() => btnAtualizarHora.classList.remove('girando'), 400);
};

// --- 4. GRADE DE JOGOS ---
const gridJogos = document.getElementById('grid-jogos');
const modalJogo = document.getElementById('modal-jogo');
const modalJogoTitulo = document.getElementById('modal-jogo-titulo') || modalJogo.querySelector('h3');
const inputCapaArquivo = document.getElementById('jogo-capa-arquivo');

let capaBase64Temp = '';
let indiceEdicaoJogo = -1;


let jogosExtras = JSON.parse(localStorage.getItem('launcher_jogos')) || [];

if (typeof JOGOS_AUTOMATICOS !== 'undefined') {
    let alterou = false;

    JOGOS_AUTOMATICOS.forEach(jogoAuto => {
        const urlAuto = jogoAuto.protocolo || jogoAuto.url;
        if (!urlAuto) return;
        const jaExiste = jogosExtras.some(j => j.url === urlAuto);
        if (!jaExiste) {
            jogosExtras.push({
                nome: jogoAuto.nome,
                url: urlAuto,
                capa: jogoAuto.icone || jogoAuto.capa || 'jogos/images/padao.jpg',
                fixo: false
            });
            alterou = true;
        }
    });

    if (alterou) {
        localStorage.setItem('launcher_jogos', JSON.stringify(jogosExtras));
    }
}

function renderizarJogos() {
    gridJogos.innerHTML = '';
    jogosExtras.forEach((j, idx) => gridJogos.appendChild(criarCardJogo(j, idx)));
}

function abrirModalEdicao(jogo, indexExtra) {
    indiceEdicaoJogo = indexExtra;
    if (modalJogoTitulo) modalJogoTitulo.textContent = 'Editar Jogo';
    document.getElementById('jogo-nome').value = jogo.nome;
    document.getElementById('jogo-url').value = jogo.url;

    if (jogo.capa && jogo.capa.startsWith('data:')) {
        capaBase64Temp = jogo.capa;
        document.getElementById('jogo-capa-url').value = 'Imagem atual mantida (ou escolha outra)';
    } else {
        capaBase64Temp = '';
        document.getElementById('jogo-capa-url').value = jogo.capa || '';
    }

    inputCapaArquivo.value = '';
    modalJogo.classList.remove('modal-oculto');
}

function criarCardJogo(jogo, indexExtra) {
    const link = document.createElement('a');
    link.href = jogo.url;
    link.className = 'card-jogo';

    const img = document.createElement('img');
    img.src = jogo.capa || 'jogos/images/padao.jpg';
    img.alt = jogo.nome;

    img.onerror = function() {
        this.onerror = null;
        this.src = 'jogos/images/padao.png';
    };

    const titulo = document.createElement('div');
    titulo.className = 'card-titulo';
    titulo.textContent = jogo.nome;

    link.appendChild(img);
    link.appendChild(titulo);

    if (!jogo.fixo) {
        const btnEdit = document.createElement('button');
        btnEdit.className = 'card-editar icone-acao';
        btnEdit.title = 'Editar Jogo';
        btnEdit.textContent = '';
        btnEdit.onclick = (e) => {
            e.preventDefault();
            e.stopPropagation();
            abrirModalEdicao(jogo, indexExtra);
        };

        const btnRem = document.createElement('button');
        btnRem.className = 'card-remover icone-acao';
        btnRem.title = 'Remover Jogo';
        btnRem.textContent = '×';
        btnRem.onclick = (e) => {
            e.preventDefault();
            e.stopPropagation();
            jogosExtras.splice(indexExtra, 1);
            localStorage.setItem('launcher_jogos', JSON.stringify(jogosExtras));
            renderizarJogos();
        };

        link.appendChild(btnEdit);
        link.appendChild(btnRem);
    }
    return link;
}

document.getElementById('menu-add-jogo').onclick = () => {
    indiceEdicaoJogo = -1;
    if (modalJogoTitulo) modalJogoTitulo.textContent = 'Adicionar Jogo';
    document.getElementById('jogo-nome').value = '';
    document.getElementById('jogo-url').value = '';
    document.getElementById('jogo-capa-url').value = '';
    inputCapaArquivo.value = '';
    capaBase64Temp = '';
    modalJogo.classList.remove('modal-oculto');
};

inputCapaArquivo.addEventListener('change', function() {
    const arquivo = this.files[0];
    if (!arquivo) return;
    const leitor = new FileReader();
    leitor.onload = (e) => {
        capaBase64Temp = e.target.result;
        document.getElementById('jogo-capa-url').value = 'Imagem selecionada do PC';
    };
    leitor.readAsDataURL(arquivo);
});

document.getElementById('btn-cancelar-jogo').onclick = () => modalJogo.classList.add('modal-oculto');

document.getElementById('btn-salvar-jogo').onclick = () => {
    const nome = document.getElementById('jogo-nome').value.trim();
    const url = document.getElementById('jogo-url').value.trim();
    const capaUrl = document.getElementById('jogo-capa-url').value.trim();

    let capaFinal = capaBase64Temp;
    if (!capaFinal || (capaUrl && !capaUrl.startsWith('Imagem '))) {
        capaFinal = capaUrl;
    }

    if (nome && url) {
        const backupJogos = [...jogosExtras];

        if (indiceEdicaoJogo >= 0) {
            jogosExtras[indiceEdicaoJogo] = { nome, url, capa: capaFinal, fixo: false };
        } else {
            jogosExtras.push({ nome, url, capa: capaFinal, fixo: false });
        }

        try {
            localStorage.setItem('launcher_jogos', JSON.stringify(jogosExtras));
            renderizarJogos();
            modalJogo.classList.add('modal-oculto');
        } catch (erro) {
            alert('Imagem muito pesada para salvar no navegador. Use uma menor ou informe o caminho (ex: images/capa.jpg).');
            jogosExtras = backupJogos;
        }
    }
};

renderizarJogos();

// --- 5. BARRA FLUTUANTE (DOCK) ---
const dockContainer = document.getElementById('dock-container');
const dockAtalhos = document.getElementById('dock-atalhos');
const modal = document.getElementById('modal-atalho');
const modalAtalhoTitulo = document.getElementById('modal-atalho-titulo') || modal.querySelector('h3');
const inputAtalhoArquivo = document.getElementById('atalho-icone-arquivo');
const btnAddAtalhoDock = document.getElementById('btn-add-atalho');

let atalhos = JSON.parse(localStorage.getItem('launcher_dock')) || [];
let indiceEdicaoAtalho = -1;
let iconeBase64Temp = '';

if (typeof ATALHOS_AUTOMATICOS !== 'undefined') {
    let alterouDock = false;

    ATALHOS_AUTOMATICOS.forEach(atalhoAuto => {
        const urlAuto = atalhoAuto.protocolo || atalhoAuto.url;
        if (!urlAuto) return;
        const jaExiste = atalhos.some(a => a.url === urlAuto);
        if (!jaExiste) {
            atalhos.push({
                nome: atalhoAuto.nome,
                url: urlAuto,
                icone: atalhoAuto.icone || ''
            });
            alterouDock = true;
        }
    });

    if (alterouDock) {
        localStorage.setItem('launcher_dock', JSON.stringify(atalhos));
    }
}

function abrirModalNovoAtalho() {
    indiceEdicaoAtalho = -1;
    if (modalAtalhoTitulo) modalAtalhoTitulo.textContent = 'Novo Atalho';
    document.getElementById('input-nome').value = '';
    document.getElementById('input-url').value = '';
    document.getElementById('input-icone').value = '';
    inputAtalhoArquivo.value = '';
    iconeBase64Temp = '';
    modal.classList.remove('modal-oculto');
}

function abrirModalEdicaoAtalho(item, index) {
    indiceEdicaoAtalho = index;
    if (modalAtalhoTitulo) modalAtalhoTitulo.textContent = 'Editar Atalho';
    document.getElementById('input-nome').value = item.nome;
    document.getElementById('input-url').value = item.url;

    if (item.icone && item.icone.startsWith('data:')) {
        iconeBase64Temp = item.icone;
        document.getElementById('input-icone').value = 'Ícone atual mantido (ou escolha outro)';
    } else {
        iconeBase64Temp = '';
        document.getElementById('input-icone').value = item.icone || '';
    }

    inputAtalhoArquivo.value = '';
    modal.classList.remove('modal-oculto');
}

function renderizarDock() {
    if (!dockContainer || !dockAtalhos) return;
    dockAtalhos.innerHTML = '';
    dockContainer.style.display = 'flex';

    atalhos.forEach((item, index) => {
        const link = document.createElement('a');
        link.href = item.url;
        link.className = 'dock-item';
        link.title = item.nome;

        if (item.icone) {
            if (item.icone.startsWith('http') || item.icone.startsWith('data:') || item.icone.includes('.') || item.icone.includes('/')) {
                const img = document.createElement('img');
                img.src = item.icone;
                img.alt = item.nome;
                img.onerror = function() {
                    this.style.display = 'none';
                };
                link.appendChild(img);
            } else {
                link.textContent = item.icone;
            }
        }

        const btnEdit = document.createElement('button');
        btnEdit.className = 'dock-editar icone-acao';
        btnEdit.title = 'Editar Atalho';
        btnEdit.textContent = '✎';
        btnEdit.onclick = (e) => {
            e.preventDefault();
            e.stopPropagation();
            abrirModalEdicaoAtalho(item, index);
        };

        const btnRem = document.createElement('button');
        btnRem.className = 'dock-remover icone-acao';
        btnRem.title = 'Remover Atalho';
        btnRem.textContent = '×';
        btnRem.onclick = (e) => {
            e.preventDefault();
            e.stopPropagation();
            atalhos.splice(index, 1);
            localStorage.setItem('launcher_dock', JSON.stringify(atalhos));
            renderizarDock();
        };

        link.appendChild(btnEdit);
        link.appendChild(btnRem);
        dockAtalhos.appendChild(link);
    });
}

const menuAddAtalho = document.getElementById('menu-add-atalho');
if (menuAddAtalho) menuAddAtalho.onclick = abrirModalNovoAtalho;
if (btnAddAtalhoDock) btnAddAtalhoDock.onclick = abrirModalNovoAtalho;

if (inputAtalhoArquivo) {
    inputAtalhoArquivo.addEventListener('change', function() {
        const arquivo = this.files[0];
        if (!arquivo) return;
        const leitor = new FileReader();
        leitor.onload = (e) => {
            iconeBase64Temp = e.target.result;
            document.getElementById('input-icone').value = 'Ícone selecionado do PC';
        };
        leitor.readAsDataURL(arquivo);
    });
}

document.getElementById('btn-cancelar').onclick = () => modal.classList.add('modal-oculto');

document.getElementById('btn-salvar').onclick = () => {
    const nome = document.getElementById('input-nome').value.trim();
    const url = document.getElementById('input-url').value.trim();
    const iconeTexto = document.getElementById('input-icone').value.trim();

    let iconeFinal = iconeBase64Temp;
    if (!iconeFinal || (iconeTexto && !iconeTexto.startsWith('Ícone '))) {
        iconeFinal = iconeTexto;
    }

    if (nome && url) {
        const backupDock = [...atalhos];

        if (indiceEdicaoAtalho >= 0) {
            atalhos[indiceEdicaoAtalho] = { nome, url, icone: iconeFinal };
        } else {
            atalhos.push({ nome, url, icone: iconeFinal });
        }

        try {
            localStorage.setItem('launcher_dock', JSON.stringify(atalhos));
            renderizarDock();
            modal.classList.add('modal-oculto');
        } catch (erro) {
            alert('Ícone muito pesado para salvar no navegador. Usa um emoji ou caminho menor.');
            atalhos = backupDock;
        }
    }
};

// --- 6. MODO DE EDIÇÃO (CTRL OU BOTÃO) ---
let edicaoFixa = false;
const btnModoEdicao = document.getElementById('btn-modo-edicao');

function alternarModoEdicao() {
    edicaoFixa = !edicaoFixa;
    atualizarEstadoEdicao();
}

function atualizarEstadoEdicao() {
    if (edicaoFixa) {
        document.body.classList.add('modo-edicao');
        if (btnModoEdicao) btnModoEdicao.textContent = '✏️ Modo de Edição: ON';
    } else {
        document.body.classList.remove('modo-edicao');
        if (btnModoEdicao) btnModoEdicao.textContent = '✏️ Modo de Edição: OFF';
    }
}

if (btnModoEdicao) {
    btnModoEdicao.onclick = (e) => {
        e.stopPropagation();
        alternarModoEdicao();
    };
}

document.addEventListener('keydown', (e) => {
    if (e.key === 'Control' && !edicaoFixa) {
        document.body.classList.add('modo-edicao');
    }
});

document.addEventListener('keyup', (e) => {
    if (e.key === 'Control' && !edicaoFixa) {
        document.body.classList.remove('modo-edicao');
    }
});

window.addEventListener('blur', () => {
    if (!edicaoFixa) {
        document.body.classList.remove('modo-edicao');
    }
});

renderizarDock();
