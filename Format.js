// Qt's JS engine doesn't support Unicode property escapes. Count letters,
// ignoring digits, punctuation, and URLs. Keep a Persian sentence starting
// with an English product name on the right, independently of the UI locale.
function direction(value, mode, fallback) {
  if (mode === "ltr" || mode === "rtl") return mode
  const text = value.replace(/(?:https?:\/\/|www\.)\S+/gi," ")
  const rtl = text.match(/[\u05d0-\u05f2\u0620-\u064a\u066e-\u066f\u0671-\u06d3\u06fa-\u06fc\u0710-\u072f\u0750-\u077f\u0780-\u07a5\u08a0-\u08c9\ufb1d-\ufdff\ufe70-\ufefc]/g)
  if (rtl) {
    const latin = text.match(/[a-zA-Z\u00c0-\u02af\u0370-\u052f\u3040-\u30ff\u3400-\u9fff]/g)
    if (!latin || rtl.length >= latin.length || text.indexOf(rtl[0]) < text.indexOf(latin[0])) return "rtl"
    return "ltr"
  }
  return /[a-zA-Z\u00c0-\u052f\u0900-\ud7af]/.test(value) ? "ltr" : fallback || "ltr"
}

function escapeHtml(text) {
  return text.replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;")
}

// Only keep text formatting from Qt's serialized document. Don't persist
// clipboard links, images, external styles, or the current theme and zoom.
function richBody(html) {
  if (!/<(?:ul|ol|li)\b|font-weight:\s*[6-9]00|font-style:\s*italic|text-decoration:/i.test(html)) return ""
  const body = /<body[^>]*>([\s\S]*)<\/body>/i.exec(html)
  if (!body) return ""
  return cleanFormatting(body[1])
}

function cleanFormatting(fragment, mode) {
  if (typeof fragment !== "string") return ""
  return fragment.replace(/<[^>]*>/g, (tag, offset) => {
    if (/^<\/(p|li|ol|ul|span)>$/.test(tag)) return tag
    if (/^<br\s*\/?>$/.test(tag)) return "<br/>"
    const block = /^<(p|li|ul|ol)\b/.exec(tag)
    if (block) {
      const empty = tag.includes("-qt-paragraph-type:empty") ? "-qt-paragraph-type:empty;" : ""
      const end = fragment.indexOf("</" + block[1] + ">",offset)
      const content = fragment.slice(offset+tag.length,end).replace(/<[^>]*>|&[^; ]+;/g,"")
      return '<' + block[1] + ' dir="' + direction(content,mode) + '" style="' + empty + 'text-align:left;white-space:pre-wrap;">'
    }
    if (!/^<span\b/.test(tag)) return ""
    const styles = tag.match(/font-weight:\s*[6-9]00|font-style:\s*italic|text-decoration:\s*(?:underline|line-through)/g)
    return '<span style="' + (styles || []).join(";") + '">'
  })
}

function edgeKey(area, event, enabled) {
  if (!enabled || event.modifiers || area.selectionStart !== area.selectionEnd || area.inputMethodComposing) return
  const up = event.key === Qt.Key_Up
  if (!up && event.key !== Qt.Key_Down) return
  const end = up ? 0 : area.length
  // Compare visual lines so wrapped paragraphs still move one row at a time.
  const here = area.cursorRectangle
  const edge = area.positionToRectangle(end)
  if (here.y < edge.y + edge.height && edge.y < here.y + here.height) {
    area.cursorPosition = end
    event.accepted = true
  }
}

// QQuickTextEdit.getText uses these QTextDocument frame delimiters for tables.
const cellMark = "\ufdd0"
const endMark = "\ufdd1"

function tableAt(lines, i) {
  const box = /^\s*[┌╔╭][─═]+[┬╦]/.test(lines[i])
  if (!box && !lines[i].includes("|")) return null
  const divider = (lines[i+1] || "").trim().replace(/^\||\|$/g, "").split("|")
  if (!box && (divider.length < 2 || !divider.every(c => /^:?-{3,}:?$/.test(c.trim())))) return null
  const rows = []
  let j = i
  for (; j < lines.length; j++) {
    const line = lines[j]
    if (box) {
      if (/^\s*[└╚╰]/.test(line)) { j++; break }
      if (/^\s*[┌╔╭├╠]/.test(line)) continue
      if (!/^\s*[│║]/.test(line)) break
    } else {
      if (j === i+1) continue
      if (!line.includes("|")) break
    }
    const separators = box ? /[│║]/g : /\|/g
    const row = []
    let start = 0, m
    function addCell(end) {
      const field = line.slice(start,end)
      const spaces = field.trim() ? field.match(/^\s*/)[0].length : Math.floor(field.length / 2)
      row.push({line:j, start:start+spaces, text:field.trim()})
    }
    while ((m = separators.exec(line))) {
      if (!box && line[m.index-1] === "\\") continue
      if (start || line.slice(0,m.index).trim()) addCell(m.index)
      start = m.index+1
    }
    if (line.slice(start).trim()) addCell(line.length)
    if (row.length<2 || (!box && row.length!==divider.length) ||
        (rows.length && row.length!==rows[0].length)) return null
    rows.push(row)
  }
  return rows.length ? {rows:rows, next:j} : null
}

function label(line) {
  return /^([\u0600-\u06ff\u200cA-Za-z][\u0600-\u06ff\u200cA-Za-z 0-9]{0,30}:)\s+/.exec(line || "")
}

// Keep the original Markdown as the source of truth. Runs record where each
// displayed range came from, including cells displayed in reverse RTL order.
function render(source, markdown, tables, border, header, mode) {
  const doc = {source:source, html:"", visual:"", flow:"", runs:[], frames:[], styled:false}
  const lines = source.split("\n")
  let offset = 0
  const offsets = lines.map(line => { const at = offset; offset += line.length+1; return at })
  function run(text, from, to, kind) {
    const start = doc.visual.length
    doc.visual += text
    doc.runs.push({a:start,b:doc.visual.length,from:from,to:to,kind:kind})
    return escapeHtml(text)
  }
  function inline(text, from, enabled, kind) {
    let html = "", pos = 0, m
    const re = /\*\*([^*]+)\*\*|__([^_]+)__|`([^`]+)`|~~([^~]+)~~/g
    while (enabled && (m = re.exec(text))) {
      if (m.index > pos) html += run(text.slice(pos,m.index),from+pos,from+m.index,kind)
      const tag = m[3] ? "code" : m[4] ? "s" : "b"
      const n = m[3] ? 1 : 2
      html += "<"+tag+">" + run(m[0].slice(n,-n),from+m.index+n,from+re.lastIndex-n,kind) + "</"+tag+">"
      doc.styled = true
      pos = re.lastIndex
    }
    if (pos < text.length || !text.length) html += run(text.slice(pos),from+pos,from+text.length,kind)
    return html
  }
  let fence = ""
  for (let i=0; i<lines.length; i++) {
    const line = lines[i], start = offsets[i]
    const mark = /^\s*(```|~~~)/.exec(line)
    if (mark && (!fence || fence===mark[1])) fence = fence ? "" : mark[1]
    const literal = !!(mark || fence)
    const table = tables && !literal && tableAt(lines,i)
    if (table) {
      const tableDir = direction(table.rows[0].map(cell => cell.text).join(" "),mode)
      doc.flow += tableDir
      const frame = {a:doc.visual.length,from:start,to:(offsets[table.next] || source.length+1)-1}
      doc.html += '<table width="100%" border="1" bordercolor="'+border+'" cellspacing="0" cellpadding="6">'
      table.rows.forEach((row,r) => {
        doc.html += "<tr>"
        if (tableDir === "rtl") row.reverse()
        row.forEach(cell => {
          const cellDir = direction(cell.text,mode,tableDir)
          doc.flow += cellDir
          const at = offsets[cell.line]+cell.start
          doc.visual += cellMark
          doc.html += (r ? "<td>" : '<td bgcolor="'+header+'">') +
            '<p dir="'+cellDir+'" style="margin:0;white-space:pre-wrap;text-align:left;">' +
            inline(cell.text,at,markdown,"cell") + "</p></td>"
        })
        doc.html += "</tr>"
      })
      doc.html += "</table>"
      doc.visual += endMark
      frame.b = doc.visual.length
      doc.frames.push(frame)
      doc.styled = true
      i = table.next-1
      continue
    }
    if (i) run("\n",start-1,start,"break")
    const dir = direction(line,mode)
    doc.flow += dir
    const enabled = markdown && !literal
    const heading = enabled && /^ {0,3}(#{1,6})[ \t]+(?=\S)/.exec(line)
    const bullet = enabled && /^(\s*)[-*•][ \t]+(?=\S)/.exec(line)
    const field = enabled && (label(lines[i-1]) || label(lines[i+1])) && label(line)
    let skip = 0, content = "", style = "margin:0;text-align:left;white-space:pre-wrap;"
    if (heading) {
      skip = heading[0].length
      style += "margin-top:8px;margin-bottom:4px;"
    } else if (bullet || field) {
      skip = bullet ? bullet[0].length : 0
      style += (dir === "rtl" ? "margin-right:" : "margin-left:")+(16+(bullet ? bullet[1].length*6 : 0))+"px;"
      content = run("• ",start,start+skip,"bullet")
      if (field) {
        skip = field[0].length
        content += "<b>"+run(line.slice(0,skip),start,start+skip,"label")+"</b>"
      }
    }
    if (heading || bullet || field) doc.styled = true
    content += inline(line.slice(skip),start+skip,enabled,"text")
    if (heading) {
      const size = [0,6,5,4,4,3,3][heading[1].length]
      content = '<font size="'+size+'"><b>'+content+'</b></font>'
    }
    // In Qt text-align:left is relative to the paragraph's writing direction.
    if (!line) style += "-qt-paragraph-type:empty;"
    doc.html += '<p dir="'+dir+'" style="'+style+'">'+(line ? content : "<br/>")+'</p>'
  }
  return doc
}

// A pasted HTML grid arrives as a QTextTable. Its frame text gives us cell
// values, while Qt's own HTML supplies the number of columns in each row.
function pastedTables(fragment, html, before, after) {
  const grids = html.match(/<table\b[\s\S]*?<\/table>/gi) || []
  let index = (before.match(/\ufdd1/g) || []).length
  let valid = true
  const result = fragment.replace(/\ufdd0[^\ufdd1]*\ufdd1/g,(frame,at) => {
    const grid = grids[index++] || ""
    const rows = grid.match(/<tr\b[\s\S]*?<\/tr>/gi) || []
    const width = rows.length && (rows[0].match(/<t[dh]\b/gi) || []).length
    const values = frame.slice(1,-1).split(cellMark)
    if (width<2 || values.length!==width*rows.length || /(?:row|col)span=/i.test(grid)) {
      valid = false
      return ""
    }
    const lines = []
    for (let r=0; r<rows.length; r++) {
      const row = values.slice(r*width,(r+1)*width)
      lines.push("| " + row.map(s=>s.replace(/\|/g,"\\|").replace(/\n/g,"<br>")).join(" | ") + " |")
      if (!r) lines.push("| " + Array(width).fill("---").join(" | ") + " |")
    }
    const left = fragment.slice(0,at) || before
    const right = fragment.slice(at+frame.length) || after
    return (left && !left.endsWith("\n") ? "\n" : "") + lines.join("\n") +
           (right && !right.startsWith("\n") ? "\n" : "")
  })
  return valid && !/[\ufdd0\ufdd1]/.test(result) ? result : null
}

// Map a Qt replacement back to the smallest source range. Never serialize
// Qt's internal cell markers or substitute the flattened text for a table.
function edit(doc, text, cursor, area) {
  const old = doc.visual
  if (old === text) return {source:doc.source, at:cursor, count:0}
  let a = 0, b = old.length, c = text.length
  while (a<b && a<c && old[a]===text[a]) a++
  if (cursor >= 0 && cursor+b>=c && cursor < a && old.slice(cursor+b-c) === text.slice(cursor)) a = cursor
  while (b>a && c>a && old[b-1]===text[c-1]) { b--; c-- }
  let insert = text.slice(a,c)
  if (/[\ufdd0\ufdd1]/.test(insert)) {
    insert = pastedTables(insert,area.text,old.slice(0,a),old.slice(b))
    if (insert===null) return null
  }
  if (!a && b===old.length) return {source:insert,at:0,count:insert.length}
  function position(x, right) {
    for (const frame of doc.frames) {
      if (x===frame.a) return frame.from ? frame.from-1 : 0
      if (x===frame.b) return frame.to
    }
    const r = doc.runs.find(t => right ? t.a<=x && x<t.b : t.a<x && x<=t.b)
      || doc.runs.find(t => t.a===x || t.b===x)
    if (!r) return -1
    if (r.kind==="bullet") return x===r.a ? r.from : r.to
    return r.from+x-r.a
  }
  let from = position(a,true), to = a===b ? from : position(b,false)
  // Opening and closing delimiters that belong to only one side of a
  // selection must not be left dangling when it spans multiple runs.
  if (b>a) {
    for (const r of doc.runs) {
      if (r.kind!=="text" && r.kind!=="cell") continue
      const token = ["**","__","~~","`"].find(t => r.from>=t.length &&
        doc.source.slice(r.from-t.length,r.from)===t && doc.source.slice(r.to,r.to+t.length)===t)
      if (!token) continue
      if (a<r.a && b>r.a && b<r.b) insert += token
      if (a>r.a && a<r.b && b>r.b) insert = token+insert
      if (a===r.a && b>r.b) from -= token.length
      if (b===r.b && a<r.a) to += token.length
    }
  }
  if (from<0 || to<from) return null
  for (const frame of doc.frames) {
    // Qt permits typing in the empty paragraphs on either side of a frame.
    // Keep an inserted paragraph separate from the table's first/last row.
    if (a===b && insert) {
      if (a===frame.a && !frame.from && !insert.endsWith("\n")) insert += "\n"
      if (a===frame.b && !insert.startsWith("\n")) insert = "\n"+insert
    }
    if (a>=frame.b || b<=frame.a) continue
    if (a<=frame.a && b>=frame.b) continue
    if (old.slice(a,b).includes(cellMark) || old.slice(a,b).includes(endMark) || /[\n|│║]/.test(insert)) return null
  }
  // Deleting an entire bold span or heading removes its markers as well.
  if (!insert && b>a) {
    for (const token of ["**","__","~~","`"]) {
      if (from>=token.length && doc.source.slice(from-token.length,from)===token &&
          doc.source.slice(to,to+token.length)===token) {
        from -= token.length
        to += token.length
        break
      }
    }
    if ((a===0 || old[a-1]==="\n") && (b===old.length || old[b]==="\n")) {
      const lineStart = doc.source.lastIndexOf("\n",from-1)+1
      if (/^ {0,3}#{1,6}\s+$/.test(doc.source.slice(lineStart,from))) from = lineStart
    }
  }
  return {source:doc.source.slice(0,from)+insert+doc.source.slice(to), at:a, count:insert.length}
}
