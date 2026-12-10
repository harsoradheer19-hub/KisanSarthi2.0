function escapeHtml(str) {
  return String(str ?? '')
    .replace(/&/g, '&amp;')
    .replace(/</g, '&lt;')
    .replace(/>/g, '&gt;')
    .replace(/"/g, '&quot;')
    .replace(/'/g, '&#39;')
}

function buildSectionSummary(title, items) {
  if (!items || items.length === 0) {
    return `No recorded entries are currently available for ${title}.`
  }
  const total = items.reduce((sum, item) => sum + (Number(item.count) || 0), 0)
  const sorted = [...items].sort((a, b) => (b.count || 0) - (a.count || 0))
  const top = sorted[0]
  const topPct = total > 0 ? ((top.count / total) * 100).toFixed(1) : '0.0'
  const second = sorted[1]
  const base = `Total recorded count is ${total} across ${items.length} ${
    items.length === 1 ? 'category' : 'categories'
  }. "${top.label}" ranks highest with ${top.count} (${topPct}% of total).`
  if (second && total > 0) {
    const secondPct = ((second.count / total) * 100).toFixed(1)
    return `${base} The second largest category is "${second.label}" with ${second.count} (${secondPct}%).`
  }
  return base
}

function renderSvgBarChart(items) {
  if (!items || items.length === 0) {
    return '<p style="color:#64748B;font-size:13px;margin:12px 0;">No data points to plot.</p>'
  }
  const sorted = [...items].sort((a, b) => (b.count || 0) - (a.count || 0))
  const max = Math.max(1, ...sorted.map((i) => Number(i.count) || 0))
  const rowHeight = 36
  const leftLabelW = 190
  const barMaxW = 360
  const rightPad = 70
  const svgW = leftLabelW + barMaxW + rightPad
  const svgH = sorted.length * rowHeight + 16

  const rowsSvg = sorted
    .map((item, idx) => {
      const y = idx * rowHeight + 12
      const count = Number(item.count) || 0
      const w = Math.max(8, Math.round((count / max) * barMaxW))
      const label = escapeHtml(item.label)
      return `
        <text x="0" y="${y + 16}" font-family="Arial, sans-serif" font-size="12" font-weight="600" fill="#172B24">${label}</text>
        <rect x="${leftLabelW}" y="${y + 4}" width="${barMaxW}" height="16" rx="8" fill="#EAF5EC"/>
        <rect x="${leftLabelW}" y="${y + 4}" width="${w}" height="16" rx="8" fill="#198754"/>
        <text x="${leftLabelW + barMaxW + 12}" y="${y + 16}" font-family="Arial, sans-serif" font-size="12" font-weight="700" fill="#14532D">${count}</text>
      `
    })
    .join('')

  return `<svg xmlns="http://www.w3.org/2000/svg" width="100%" viewBox="0 0 ${svgW} ${svgH}" style="max-width:680px;display:block;margin:10px 0;">${rowsSvg}</svg>`
}

function renderReportBlock({ title, subtitle, items }) {
  const total = (items || []).reduce((sum, item) => sum + (Number(item.count) || 0), 0)
  const summary = buildSectionSummary(title, items)
  const sorted = [...(items || [])].sort((a, b) => (b.count || 0) - (a.count || 0))

  const rowsHtml =
    sorted.length === 0
      ? '<tr><td colspan="3" style="text-align:center;color:#64748B;">No records available</td></tr>'
      : sorted
          .map((item) => {
            const count = Number(item.count) || 0
            const share = total > 0 ? ((count / total) * 100).toFixed(1) : '0.0'
            return `<tr>
              <td style="text-transform:capitalize;font-weight:600;">${escapeHtml(item.label)}</td>
              <td style="text-align:right;font-weight:700;color:#14532D;">${count}</td>
              <td style="text-align:right;">${share}%</td>
            </tr>`
          })
          .join('')

  return `
    <section class="card">
      <h2>${escapeHtml(title)}</h2>
      ${subtitle ? `<p class="sub">${escapeHtml(subtitle)}</p>` : ''}
      <div class="summary-box">
        <strong>Brief Summary:</strong> ${escapeHtml(summary)}
      </div>
      <div class="chart-wrap">
        ${renderSvgBarChart(sorted)}
      </div>
      <table>
        <thead>
          <tr>
            <th>Category</th>
            <th style="text-align:right;">Count</th>
            <th style="text-align:right;">Share</th>
          </tr>
        </thead>
        <tbody>${rowsHtml}</tbody>
      </table>
    </section>
  `
}

export function downloadAnalyticsReport({ reportTitle, filename, sections, meta = {} }) {
  const generatedAt = new Date().toLocaleString()
  const blocksHtml = sections.map(renderReportBlock).join('')
  const html = `<!DOCTYPE html>
<html lang="en">
<head>
  <meta charset="UTF-8" />
  <title>${escapeHtml(reportTitle)} — Kisan Sarthi</title>
  <style>
    body { font-family: -apple-system, BlinkMacSystemFont, "Segoe UI", Roboto, Arial, sans-serif; background: #F8FBF8; color: #172B24; margin: 0; padding: 28px; }
    .container { max-width: 820px; margin: 0 auto; }
    .header { display: flex; justify-content: space-between; align-items: flex-start; border-bottom: 2px solid #198754; padding-bottom: 14px; margin-bottom: 20px; gap: 16px; }
    .brand { font-size: 13px; font-weight: 700; color: #198754; text-transform: uppercase; letter-spacing: 0.04em; }
    h1 { margin: 4px 0 4px; font-size: 22px; color: #14532D; }
    .meta { font-size: 12px; color: #64748B; }
    .print-btn { background: #198754; color: #FFFFFF; border: none; border-radius: 8px; padding: 9px 14px; font-size: 12.5px; font-weight: 600; cursor: pointer; }
    .card { background: #FFFFFF; border: 1px solid #DDE7DF; border-radius: 14px; padding: 20px; margin-bottom: 18px; page-break-inside: avoid; }
    h2 { margin: 0 0 4px; font-size: 17px; color: #172B24; }
    .sub { margin: 0 0 10px; font-size: 12px; color: #64748B; }
    .summary-box { background: #EAF5EC; border-left: 4px solid #198754; padding: 10px 12px; border-radius: 8px; font-size: 13px; line-height: 1.5; margin: 10px 0 14px; color: #172B24; }
    .chart-wrap { margin: 8px 0 14px; }
    table { width: 100%; border-collapse: collapse; font-size: 13px; }
    th { background: #198754; color: #FFFFFF; text-align: left; padding: 8px 10px; font-size: 12px; }
    td { border-bottom: 1px solid #E5EDE7; padding: 8px 10px; }
    @media print {
      body { background: #FFFFFF; padding: 12px; }
      .print-btn { display: none; }
    }
  </style>
</head>
<body>
  <div class="container">
    <div class="header">
      <div>
        <div class="brand">Kisan Sarthi — Har Kisan Ka Sarthi</div>
        <h1>${escapeHtml(reportTitle)}</h1>
        <div class="meta">Generated: ${escapeHtml(generatedAt)}${
    meta.state ? ` • State Context: ${escapeHtml(meta.state)}` : ''
  }${meta.crop ? ` • Crop Filter: ${escapeHtml(meta.crop)}` : ''}</div>
      </div>
      <button class="print-btn" onclick="window.print()">Print / Save PDF</button>
    </div>
    ${blocksHtml}
  </div>
</body>
</html>`

  const blob = new Blob([html], { type: 'text/html;charset=utf-8' })
  const url = URL.createObjectURL(blob)
  const link = document.createElement('a')
  link.href = url
  link.download = filename
  document.body.appendChild(link)
  link.click()
  document.body.removeChild(link)
  setTimeout(() => URL.revokeObjectURL(url), 1000)
}
