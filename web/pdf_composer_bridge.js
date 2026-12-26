/**
 * Ponte offline local do TaskFlow para composição de PDFs da Nota SAP no Flutter Web,
 * utilizando exclusivamente a biblioteca local `web/vendor/pdf-lib-1.17.1/pdf-lib.min.js`.
 *
 * Responsabilidades:
 * - Carregar o PDF base gerado pelo Flutter (relatório gerencial + fotos + histórico);
 * - Copiar páginas de PDFs de origem válidos e não criptografados com página separadora A4;
 * - Preservar proteção de PDFs criptografados sem jamais tentar contorná-la;
 * - Incorporar byte a byte todos os arquivos originais lidos (/Names /EmbeddedFiles e /AF);
 * - Nunca emitir URLs assinadas, tokens, caminhos internos ou segredos.
 */
(function (globalScope) {
  'use strict';

  var A4_WIDTH = 595.28;
  var A4_HEIGHT = 841.89;
  var MARGIN_X = 40;
  var CONTENT_WIDTH = A4_WIDTH - MARGIN_X * 2;

  function getPdfLib() {
    if (!globalScope || typeof globalScope.PDFLib === 'undefined') {
      return null;
    }
    var lib = globalScope.PDFLib;
    if (!lib || typeof lib.PDFDocument === 'undefined') {
      return null;
    }
    return lib;
  }

  function isAvailable() {
    return getPdfLib() !== null;
  }

  function yieldToUiThread() {
    return new Promise(function (resolve) {
      setTimeout(resolve, 0);
    });
  }

  function base64ToUint8Array(base64) {
    var binary = atob(base64);
    var len = binary.length;
    var bytes = new Uint8Array(len);
    for (var i = 0; i < len; i++) {
      bytes[i] = binary.charCodeAt(i);
    }
    return bytes;
  }

  function uint8ArrayToBase64(bytes) {
    var chunkSize = 0x8000;
    var parts = [];
    for (var i = 0; i < bytes.length; i += chunkSize) {
      var end = Math.min(i + chunkSize, bytes.length);
      var chunk = '';
      for (var j = i; j < end; j++) {
        chunk += String.fromCharCode(bytes[j]);
      }
      parts.push(chunk);
    }
    return btoa(parts.join(''));
  }

  function hasPdfHeader(bytes) {
    if (!bytes || bytes.length < 5) return false;
    var limit = Math.min(bytes.length, 1024) - 5;
    for (var i = 0; i <= limit; i++) {
      if (
        bytes[i] === 0x25 &&
        bytes[i + 1] === 0x50 &&
        bytes[i + 2] === 0x44 &&
        bytes[i + 3] === 0x46 &&
        bytes[i + 4] === 0x2d
      ) {
        return true;
      }
    }
    return false;
  }

  function sanitizeWinAnsiText(input) {
    if (input === null || typeof input === 'undefined') return '';
    var normalized = String(input)
      .replace(/\r\n/g, '\n')
      .replace(/\r/g, '\n')
      .replace(/\t/g, ' ')
      .replace(/\u00A0/g, ' ')
      .replace(/[\u2013\u2014\u2015\u2212]/g, '-')
      .replace(/[\u2018\u2019]/g, "'")
      .replace(/[\u201C\u201D]/g, '"')
      .replace(/\u2026/g, '...')
      .replace(/[\u2022\u25AA\u25AB]/g, '-');

    var out = '';
    for (var i = 0; i < normalized.length; i++) {
      var code = normalized.charCodeAt(i);
      if (code === 0x0a) {
        out += ' ';
      } else if ((code >= 0x20 && code <= 0x7e) || (code >= 0xa0 && code <= 0xff)) {
        out += normalized.charAt(i);
      } else {
        out += ' ';
      }
    }
    return out.replace(/ {2,}/g, ' ').trim();
  }

  function sanitizeSafeDescription(legenda, fallback) {
    var clean = sanitizeWinAnsiText(legenda);
    if (!clean) return fallback;
    var lower = clean.toLowerCase();
    if (
      lower.indexOf('http://') !== -1 ||
      lower.indexOf('https://') !== -1 ||
      lower.indexOf('token=') !== -1 ||
      lower.indexOf('sig=') !== -1 ||
      lower.indexOf('eyj') !== -1
    ) {
      return fallback;
    }
    if (clean.length > 240) {
      return clean.substring(0, 237) + '...';
    }
    return clean;
  }

  function isEncryptionError(err) {
    if (!err) return false;
    var text = (String(err.name || '') + ' ' + String(err.message || err)).toLowerCase();
    return (
      text.indexOf('encrypt') !== -1 ||
      text.indexOf('password') !== -1 ||
      text.indexOf('decrypt') !== -1 ||
      text.indexOf('cipher') !== -1
    );
  }

  function wrapLines(text, font, fontSize, maxWidth) {
    var safe = sanitizeWinAnsiText(text);
    if (!safe) return [];
    var words = safe.split(' ');
    var lines = [];
    var current = '';

    for (var i = 0; i < words.length; i++) {
      var word = words[i];
      if (!word) continue;

      if (font.widthOfTextAtSize(word, fontSize) > maxWidth) {
        if (current) {
          lines.push(current);
          current = '';
        }
        var part = '';
        for (var c = 0; c < word.length; c++) {
          var nextPart = part + word.charAt(c);
          if (part && font.widthOfTextAtSize(nextPart, fontSize) > maxWidth) {
            lines.push(part);
            part = word.charAt(c);
          } else {
            part = nextPart;
          }
        }
        if (part) {
          current = part;
        }
        continue;
      }

      var candidate = current ? current + ' ' + word : word;
      if (font.widthOfTextAtSize(candidate, fontSize) <= maxWidth) {
        current = candidate;
      } else {
        if (current) lines.push(current);
        current = word;
      }
    }

    if (current) lines.push(current);
    return lines;
  }

  function addPdfSeparatorPage(pdfLib, finalDoc, fonts, info) {
    var rgb = pdfLib.rgb;
    var page = finalDoc.addPage([A4_WIDTH, A4_HEIGHT]);

    var corAcento = rgb(0.118, 0.227, 0.541);
    var corMarca = rgb(0.059, 0.090, 0.165);
    var corTexto = rgb(0.067, 0.094, 0.153);
    var corRotulo = rgb(0.216, 0.255, 0.318);
    var corBorda = rgb(0.796, 0.835, 0.882);
    var corFundoCard = rgb(0.973, 0.980, 0.988);
    var corAlertaFundo = rgb(0.996, 0.949, 0.949);
    var corAlertaBorda = rgb(0.600, 0.106, 0.106);
    var corAlertaTexto = rgb(0.498, 0.114, 0.114);

    // Cabeçalho visual da folha divisória
    page.drawRectangle({
      x: MARGIN_X,
      y: A4_HEIGHT - 86,
      width: CONTENT_WIDTH,
      height: 46,
      color: corAcento,
    });

    page.drawText(sanitizeWinAnsiText(info.referenciaTarefa
      ? 'TaskFlow - Anexo PDF da tarefa'
      : 'TaskFlow - Anexo PDF da Nota SAP'), {
      x: MARGIN_X + 14,
      y: A4_HEIGHT - 59,
      size: 13,
      font: fonts.bold,
      color: rgb(1, 1, 1),
    });

    page.drawText(
      sanitizeWinAnsiText(
        info.numeroNota
          ? 'Nota SAP: ' + info.numeroNota + ' | Anexo PDF ' + info.indicePdf
          : info.referenciaTarefa
            ? 'Tarefa: ' + info.referenciaTarefa + ' | Anexo PDF ' + info.indicePdf
            : 'Anexo PDF ' + info.indicePdf
      ),
      {
        x: MARGIN_X + 14,
        y: A4_HEIGHT - 75,
        size: 9,
        font: fonts.regular,
        color: rgb(0.88, 0.92, 1),
      }
    );

    var cursorY = A4_HEIGHT - 120;

    function drawWrappedBlock(label, value, fontSize, isBold) {
      if (!value) return;
      page.drawText(sanitizeWinAnsiText(label), {
        x: MARGIN_X,
        y: cursorY,
        size: 8.5,
        font: fonts.bold,
        color: corRotulo,
      });
      cursorY -= 14;

      var fontToUse = isBold ? fonts.bold : fonts.regular;
      var lines = wrapLines(value, fontToUse, fontSize, CONTENT_WIDTH);
      for (var i = 0; i < lines.length; i++) {
        if (cursorY < 90) break;
        page.drawText(lines[i], {
          x: MARGIN_X,
          y: cursorY,
          size: fontSize,
          font: fontToUse,
          color: corTexto,
        });
        cursorY -= fontSize + 4;
      }
      cursorY -= 10;
    }

    drawWrappedBlock('Documento anexado:', info.nomeExibicao || info.nomeArquivo, 12, true);
    drawWrappedBlock('Arquivo original incorporado no PDF:', info.nomeArquivo, 9.5, false);

    if (info.legenda) {
      drawWrappedBlock('Legenda:', info.legenda, 9.5, false);
    }

    // Caixa de status (informativa ou alerta)
    var statusLines = wrapLines(info.mensagemStatus, fonts.bold, 9.5, CONTENT_WIDTH - 24);
    var boxHeight = Math.max(44, statusLines.length * 14 + 22);
    var boxY = Math.max(90, cursorY - boxHeight);

    page.drawRectangle({
      x: MARGIN_X,
      y: boxY,
      width: CONTENT_WIDTH,
      height: boxHeight,
      color: info.ehAlerta ? corAlertaFundo : corFundoCard,
      borderColor: info.ehAlerta ? corAlertaBorda : corBorda,
      borderWidth: 1,
    });

    var textY = boxY + boxHeight - 18;
    for (var s = 0; s < statusLines.length; s++) {
      page.drawText(statusLines[s], {
        x: MARGIN_X + 12,
        y: textY,
        size: 9.5,
        font: fonts.bold,
        color: info.ehAlerta ? corAlertaTexto : corMarca,
      });
      textY -= 14;
    }

    // Rodapé discreto
    page.drawLine({
      start: { x: MARGIN_X, y: 42 },
      end: { x: A4_WIDTH - MARGIN_X, y: 42 },
      thickness: 0.7,
      color: corBorda,
    });

    page.drawText(
      sanitizeWinAnsiText(
        'TaskFlow - Composição local de PDF com páginas originais e anexos incorporados'
      ),
      {
        x: MARGIN_X,
        y: 28,
        size: 7.5,
        font: fonts.regular,
        color: corRotulo,
      }
    );
  }

  async function composePdfCore(pdfLib, baseBytes, payload, rawBytesOverrideList) {
    var finalDoc = await pdfLib.PDFDocument.load(baseBytes);
    var attachments = Array.isArray(payload.attachments)
      ? payload.attachments
      : [];
    var numeroNota = payload.numeroNota ? String(payload.numeroNota) : '';
    var referenciaTarefa = payload.referenciaTarefa ? String(payload.referenciaTarefa) : '';

    var cachedFonts = null;
    async function getFonts() {
      if (!cachedFonts) {
        cachedFonts = {
          regular: await finalDoc.embedFont(pdfLib.StandardFonts.Helvetica),
          bold: await finalDoc.embedFont(pdfLib.StandardFonts.HelveticaBold),
        };
      }
      return cachedFonts;
    }

    var results = [];
    var pdfCounter = 0;

    for (var i = 0; i < attachments.length; i++) {
      await yieldToUiThread();
      var att = attachments[i];
      var chave = String(att.chaveCorrelacao || '');
      var nomeArquivo = String(att.nomeArquivo || 'anexo_' + (i + 1) + '.bin');
      var nomeExibicao = String(att.nomeExibicao || nomeArquivo);
      var mimeType = String(att.mimeType || 'application/octet-stream');
      var legendaSegura = sanitizeSafeDescription(att.legenda, '');
      var ehPdf = Boolean(att.ehPdf);
      var ehImagem = Boolean(att.ehImagem);
      var deveIncorporarBinario = att.incorporarOriginal !== false;
      var notaRefAnexo = att.numeroNota ? String(att.numeroNota) : numeroNota;

      var overrideBytes =
        Array.isArray(rawBytesOverrideList) && i < rawBytesOverrideList.length
          ? rawBytesOverrideList[i]
          : null;
      var rawBytes = null;
      if (overrideBytes && overrideBytes.byteLength > 0) {
        rawBytes =
          overrideBytes instanceof Uint8Array
            ? overrideBytes
            : new Uint8Array(overrideBytes);
      } else if (att.bytesBase64) {
        rawBytes = base64ToUint8Array(att.bytesBase64);
      }

      if (!rawBytes) {
        results.push({
          chaveCorrelacao: chave,
          nomeArquivoIncorporado: nomeArquivo,
          status: 'naoLido',
          paginasCopiadas: 0,
          originalIncorporado: false,
          detalhe: 'Arquivo indisponível para leitura.',
        });
        continue;
      }

      var originalIncorporado = false;

      // 1) Incorporação do binário original byte a byte (Embedded File / Associated File)
      if (!deveIncorporarBinario) {
        originalIncorporado = false;
      } else if (typeof finalDoc.attach === 'function') {
        try {
          var attachOptions = {
            mimeType: mimeType,
            description: sanitizeSafeDescription(
              legendaSegura,
              'Arquivo original anexado: ' + nomeArquivo
            ),
          };
          if (pdfLib.AFRelationship && pdfLib.AFRelationship.Supplement) {
            attachOptions.afRelationship = pdfLib.AFRelationship.Supplement;
          }
          await finalDoc.attach(rawBytes, nomeArquivo, attachOptions);
          originalIncorporado = true;
        } catch (_) {
          originalIncorporado = false;
        }
      }

      // 2) Se for PDF de origem, copiar páginas sem contornar criptografia
      if (ehPdf) {
        pdfCounter += 1;

        if (!hasPdfHeader(rawBytes)) {
          var fontsInvalid = await getFonts();
          addPdfSeparatorPage(pdfLib, finalDoc, fontsInvalid, {
            numeroNota: notaRefAnexo,
            referenciaTarefa: referenciaTarefa,
            indicePdf: pdfCounter,
            nomeExibicao: nomeExibicao,
            nomeArquivo: nomeArquivo,
            legenda: legendaSegura,
            ehAlerta: true,
            mensagemStatus:
              'Não foi possível copiar páginas deste anexo porque o arquivo não possui cabeçalho %PDF- válido. O arquivo original foi incorporado ao PDF.',
          });
          results.push({
            chaveCorrelacao: chave,
            nomeArquivoIncorporado: nomeArquivo,
            status: 'semVisualizacaoOriginalIncorporado',
            paginasCopiadas: 0,
            originalIncorporado: originalIncorporado,
            detalhe:
              'Arquivo PDF sem cabeçalho %PDF- válido; arquivo original incorporado.',
          });
          continue;
        }

        try {
          // Nunca usar ignoreEncryption: true — proteção por senha deve ser preservada.
          var srcDoc = await pdfLib.PDFDocument.load(rawBytes, {
            ignoreEncryption: false,
          });

          if (srcDoc.isEncrypted) {
            var fontsEnc = await getFonts();
            addPdfSeparatorPage(pdfLib, finalDoc, fontsEnc, {
              numeroNota: notaRefAnexo,
              referenciaTarefa: referenciaTarefa,
              indicePdf: pdfCounter,
              nomeExibicao: nomeExibicao,
              nomeArquivo: nomeArquivo,
              legenda: legendaSegura,
              ehAlerta: true,
              mensagemStatus:
                'PDF protegido por senha/criptografia. A proteção original foi preservada e não foi contornada; o arquivo original foi incorporado integralmente a este relatório.',
            });
            results.push({
              chaveCorrelacao: chave,
              nomeArquivoIncorporado: nomeArquivo,
              status: 'pdfProtegidoIncorporado',
              paginasCopiadas: 0,
              originalIncorporado: originalIncorporado,
              detalhe:
                'PDF protegido por senha/criptografia; proteção preservada e original incorporado.',
            });
            continue;
          }

          var indices = srcDoc.getPageIndices();
          if (!indices || indices.length === 0) {
            var fontsEmpty = await getFonts();
            addPdfSeparatorPage(pdfLib, finalDoc, fontsEmpty, {
              numeroNota: notaRefAnexo,
              referenciaTarefa: referenciaTarefa,
              indicePdf: pdfCounter,
              nomeExibicao: nomeExibicao,
              nomeArquivo: nomeArquivo,
              legenda: legendaSegura,
              ehAlerta: true,
              mensagemStatus:
                'O PDF de origem não contém páginas renderizáveis. O arquivo original foi incorporado integralmente a este relatório.',
            });
            results.push({
              chaveCorrelacao: chave,
              nomeArquivoIncorporado: nomeArquivo,
              status: 'semVisualizacaoOriginalIncorporado',
              paginasCopiadas: 0,
              originalIncorporado: originalIncorporado,
              detalhe:
                'PDF de origem sem páginas renderizáveis; arquivo original incorporado.',
            });
            continue;
          }

          var copiedPages = await finalDoc.copyPages(srcDoc, indices);
          var totalPaginas = copiedPages.length;
          var fontsOk = await getFonts();
          addPdfSeparatorPage(pdfLib, finalDoc, fontsOk, {
            numeroNota: notaRefAnexo,
            referenciaTarefa: referenciaTarefa,
            indicePdf: pdfCounter,
            nomeExibicao: nomeExibicao,
            nomeArquivo: nomeArquivo,
            legenda: legendaSegura,
            ehAlerta: false,
            mensagemStatus:
              totalPaginas === 1
                ? 'A página seguinte foi copiada integralmente do PDF de origem. O arquivo original também está incorporado neste relatório.'
                : 'As ' +
                  totalPaginas +
                  ' páginas seguintes foram copiadas integralmente do PDF de origem. O arquivo original também está incorporado neste relatório.',
          });

          for (var p = 0; p < copiedPages.length; p++) {
            finalDoc.addPage(copiedPages[p]);
          }

          results.push({
            chaveCorrelacao: chave,
            nomeArquivoIncorporado: nomeArquivo,
            status: 'paginasPdfCopiadas',
            paginasCopiadas: totalPaginas,
            originalIncorporado: originalIncorporado,
            detalhe:
              totalPaginas === 1
                ? '1 página copiada do PDF de origem; arquivo original incorporado.'
                : totalPaginas +
                  ' páginas copiadas do PDF de origem; arquivo original incorporado.',
          });
        } catch (pdfErr) {
          var protegido = isEncryptionError(pdfErr);
          var fontsErr = await getFonts();
          addPdfSeparatorPage(pdfLib, finalDoc, fontsErr, {
            numeroNota: notaRefAnexo,
            referenciaTarefa: referenciaTarefa,
            indicePdf: pdfCounter,
            nomeExibicao: nomeExibicao,
            nomeArquivo: nomeArquivo,
            legenda: legendaSegura,
            ehAlerta: true,
            mensagemStatus: protegido
              ? 'PDF protegido por senha/criptografia. A proteção original foi preservada e não foi contornada; o arquivo original foi incorporado integralmente a este relatório.'
              : 'Não foi possível renderizar as páginas deste PDF de origem. O arquivo original foi incorporado integralmente a este relatório.',
          });
          results.push({
            chaveCorrelacao: chave,
            nomeArquivoIncorporado: nomeArquivo,
            status: protegido
              ? 'pdfProtegidoIncorporado'
              : 'semVisualizacaoOriginalIncorporado',
            paginasCopiadas: 0,
            originalIncorporado: originalIncorporado,
            detalhe: protegido
              ? 'PDF protegido por senha/criptografia; proteção preservada e original incorporado.'
              : 'Não foi possível copiar páginas do PDF de origem; arquivo original incorporado.',
          });
        }
        continue;
      }

      // 3) Imagens e demais formatos (original já incorporado acima)
      results.push({
        chaveCorrelacao: chave,
        nomeArquivoIncorporado: nomeArquivo,
        status: ehImagem
          ? 'imagemRenderizada'
          : 'semVisualizacaoOriginalIncorporado',
        paginasCopiadas: 0,
        originalIncorporado: originalIncorporado,
        detalhe: ehImagem
          ? 'Imagem incluída no relatório; arquivo original incorporado.'
          : 'Formato sem visualização direta em página; arquivo original incorporado.',
      });
    }

    await yieldToUiThread();
    var finalBytes = await finalDoc.save({ useObjectStreams: false });
    return { finalBytes: finalBytes, results: results };
  }

  async function composePdf(payloadJson) {
    try {
      var pdfLib = getPdfLib();
      if (!pdfLib) {
        return JSON.stringify({
          ok: false,
          error: 'Biblioteca local pdf-lib indisponível no navegador.',
        });
      }

      var payload =
        typeof payloadJson === 'string' ? JSON.parse(payloadJson) : payloadJson;
      if (!payload || !payload.basePdfBase64) {
        return JSON.stringify({
          ok: false,
          error: 'Payload inválido: PDF base ausente.',
        });
      }

      var baseBytes = base64ToUint8Array(payload.basePdfBase64);
      var composed = await composePdfCore(pdfLib, baseBytes, payload, null);
      return JSON.stringify({
        ok: true,
        pdfBase64: uint8ArrayToBase64(composed.finalBytes),
        results: composed.results,
      });
    } catch (err) {
      return JSON.stringify({
        ok: false,
        error:
          err && err.message
            ? String(err.message)
            : 'Falha ao compor PDF no navegador.',
      });
    }
  }

  /**
   * Ponte binaria zero-copy (Uint8Array direto Dart <-> JS sem Base64/JSON gigante de 200+ MB).
   */
  async function composePdfBinary(basePdfBytes, metadataJson, rawBytesArray) {
    try {
      var pdfLib = getPdfLib();
      if (!pdfLib) {
        return {
          ok: false,
          error: 'Biblioteca local pdf-lib indisponível no navegador.',
        };
      }
      var payload =
        typeof metadataJson === 'string' ? JSON.parse(metadataJson) : metadataJson;
      var baseBytes =
        basePdfBytes instanceof Uint8Array
          ? basePdfBytes
          : new Uint8Array(basePdfBytes);
      var list = Array.isArray(rawBytesArray) ? rawBytesArray : [];
      var composed = await composePdfCore(pdfLib, baseBytes, payload || {}, list);
      return {
        ok: true,
        pdfBytes: composed.finalBytes,
        resultsJson: JSON.stringify(composed.results),
      };
    } catch (err) {
      return {
        ok: false,
        error:
          err && err.message
            ? String(err.message)
            : 'Falha ao compor PDF binário no navegador.',
      };
    }
  }

  async function extractVideoFrame(payloadJson) {
    return new Promise(function (resolve) {
      var settled = false;
      var objectUrl = null;
      var video = null;
      var timer = null;

      function finish(resultObj) {
        if (settled) return;
        settled = true;
        if (timer) {
          clearTimeout(timer);
          timer = null;
        }
        if (video) {
          try {
            video.pause();
            video.removeAttribute('src');
            video.load();
            if (video.parentNode) {
              video.parentNode.removeChild(video);
            }
          } catch (_) {}
          video = null;
        }
        if (objectUrl && typeof URL !== 'undefined' && URL.revokeObjectURL) {
          try {
            URL.revokeObjectURL(objectUrl);
          } catch (_) {}
          objectUrl = null;
        }
        resolve(JSON.stringify(resultObj));
      }

      try {
        if (typeof document === 'undefined' || typeof Blob === 'undefined' || typeof URL === 'undefined') {
          finish({ ok: false, error: 'DOM indisponível para captura de vídeo.' });
          return;
        }
        var payload =
          typeof payloadJson === 'string' ? JSON.parse(payloadJson) : payloadJson;
        if (!payload || !payload.bytesBase64) {
          finish({ ok: false, error: 'Bytes do vídeo ausentes.' });
          return;
        }

        var rawBytes = base64ToUint8Array(payload.bytesBase64);
        var mimeType = String(payload.mimeType || 'video/mp4');
        var blob = new Blob([rawBytes], { type: mimeType });
        objectUrl = URL.createObjectURL(blob);

        video = document.createElement('video');
        video.muted = true;
        video.defaultMuted = true;
        video.playsInline = true;
        video.preload = 'auto';
        video.style.position = 'fixed';
        video.style.left = '-9999px';
        video.style.width = '1px';
        video.style.height = '1px';
        video.style.opacity = '0';

        timer = setTimeout(function () {
          finish({ ok: false, error: 'Tempo esgotado ao decodificar quadro do vídeo.' });
        }, 4000);

        function captureCurrentFrame() {
          try {
            var vw = video.videoWidth || 0;
            var vh = video.videoHeight || 0;
            if (vw <= 0 || vh <= 0) {
              finish({ ok: false, error: 'Dimensões do vídeo indisponíveis.' });
              return;
            }
            var maxDim = 1280;
            var scale = Math.min(1, maxDim / Math.max(vw, vh));
            var cw = Math.max(1, Math.round(vw * scale));
            var ch = Math.max(1, Math.round(vh * scale));
            var canvas = document.createElement('canvas');
            canvas.width = cw;
            canvas.height = ch;
            var ctx = canvas.getContext('2d');
            if (!ctx) {
              finish({ ok: false, error: 'Contexto 2D indisponível.' });
              return;
            }
            ctx.drawImage(video, 0, 0, cw, ch);
            var dataUrl = canvas.toDataURL('image/jpeg', 0.84);
            var commaIdx = dataUrl.indexOf(',');
            var b64 = commaIdx >= 0 ? dataUrl.substring(commaIdx + 1) : '';
            if (!b64) {
              finish({ ok: false, error: 'Falha ao serializar JPEG do quadro.' });
              return;
            }
            finish({
              ok: true,
              jpegBase64: b64,
              width: cw,
              height: ch,
              durationSeconds: isFinite(video.duration) ? video.duration : null,
            });
          } catch (capErr) {
            finish({
              ok: false,
              error: capErr && capErr.message ? String(capErr.message) : 'Erro ao capturar quadro.',
            });
          }
        }

        var seekAttempted = false;
        video.addEventListener('error', function () {
          finish({ ok: false, error: 'Formato de vídeo não decodificável pelo navegador.' });
        });

        video.addEventListener('loadeddata', function () {
          if (seekAttempted) return;
          seekAttempted = true;
          try {
            var dur = isFinite(video.duration) && video.duration > 0 ? video.duration : 0;
            var target = dur > 0.2 ? Math.min(0.5, dur * 0.25) : 0;
            if (target > 0) {
              var seekFallback = setTimeout(function () {
                captureCurrentFrame();
              }, 1200);
              video.addEventListener(
                'seeked',
                function () {
                  clearTimeout(seekFallback);
                  captureCurrentFrame();
                },
                { once: true }
              );
              video.currentTime = target;
            } else {
              captureCurrentFrame();
            }
          } catch (_) {
            captureCurrentFrame();
          }
        });

        if (document.body) {
          document.body.appendChild(video);
        }
        video.src = objectUrl;
        video.load();
      } catch (err) {
        finish({
          ok: false,
          error: err && err.message ? String(err.message) : 'Erro inesperado na captura do vídeo.',
        });
      }
    });
  }

  globalScope.taskflowPdfComposer = {
    isAvailable: isAvailable,
    composePdf: composePdf,
    composePdfBinary: composePdfBinary,
    extractVideoFrame: extractVideoFrame,
  };
})(typeof window !== 'undefined' ? window : globalThis);
