document.addEventListener('click', (e) => {
  const presetBtn = e.target.closest('.preset-btn');
  if (presetBtn) {
    const body = presetBtn.closest('.op-body');
    const values = JSON.parse(presetBtn.dataset.preset || '{}');
    Object.entries(values).forEach(([k, v]) => {
      const input = body.querySelector(`[name="${k}"]`);
      if (input) input.value = v;
    });
    return;
  }

  const delBtn = e.target.closest('form[data-confirm] button[type="submit"]');
  if (delBtn) {
    const form = delBtn.closest('form');
    if (!window.confirm(form.dataset.confirm)) e.preventDefault();
  }
});

document.addEventListener('submit', async (e) => {
  const opForm = e.target.closest('.op-form');
  if (!opForm) return;
  e.preventDefault();

  const body = opForm.closest('.op-body');
  const opId = body.dataset.opId;
  const out = body.querySelector('.op-response');
  const params = {};
  new FormData(opForm).forEach((v, k) => { params[k] = v; });

  out.hidden = false;
  out.innerHTML = '<div class="muted">Đang thực thi trên MySQL...</div>';

  try {
    const resp = await fetch('/explorer/execute', {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ opId, params }),
    });
    const data = await resp.json();
    renderSqlResponse(out, data);
  } catch (err) {
    out.innerHTML = `<div class="banner banner-error">Lỗi kết nối server: ${esc(err.message)}</div>`;
  }
});

// S1: filter category options when transaction_type radio changes
const txForm = document.getElementById('tx-form');
if (txForm) {
  const catSelect = txForm.querySelector('#category_id');
  const radios = txForm.querySelectorAll('input[name="transaction_type"]');
  const syncCats = () => {
    const chosen = txForm.querySelector('input[name="transaction_type"]:checked')?.value;
    if (!catSelect || !chosen) return;
    Array.from(catSelect.options).forEach((opt) => {
      const t = opt.dataset.catType;
      if (!t) return;
      opt.hidden = t !== chosen;
      opt.disabled = t !== chosen;
      if (opt.selected && opt.hidden) catSelect.value = '';
    });
  };
  radios.forEach((r) => r.addEventListener('change', syncCats));
  syncCats();
}

document.querySelectorAll('.bar-fill[data-width]').forEach((el) => {
  el.style.width = `${el.dataset.width}%`;
});

function esc(s) {
  return String(s ?? '').replace(/[&<>"']/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c]));
}

function renderSqlResponse(el, data) {
  const statusChip = data.ok
    ? `<span class="chip chip-ok">200 OK · ${data.durationMs} ms</span>`
    : `<span class="chip chip-warn">SQL ERROR${data.error?.sqlState ? ' ' + esc(data.error.sqlState) : ''} · ${data.durationMs ?? 0} ms</span>`;

  const sqlLine = `<div><code>${esc(data.sqlPreview || '')}</code> · args: <code>${esc(JSON.stringify(data.params || []))}</code></div>`;

  if (!data.ok) {
    el.innerHTML = `
      <div class="res-head">${statusChip}${sqlLine}</div>
      <div class="banner banner-error" style="margin-bottom:6px;">${esc(data.error?.message || 'Lỗi SQL')}</div>
      <pre class="code-box">${esc(JSON.stringify(data.error, null, 2))}</pre>`;
    return;
  }

  const rows = Array.isArray(data.rows) ? data.rows : [];
  let tableHtml = '<p class="muted">Thực thi thành công (0 dòng trả về).</p>';
  if (rows.length && rows[0] && typeof rows[0] === 'object' && !('affectedRows' in rows[0])) {
    const cols = Object.keys(rows[0]);
    const head = cols.map((c) => `<th>${esc(c)}</th>`).join('');
    const bodyRows = rows.map((r) => `<tr>${cols.map((c) => `<td>${esc(r[c])}</td>`).join('')}</tr>`).join('');
    tableHtml = `<div class="table-wrap"><table><thead><tr>${head}</tr></thead><tbody>${bodyRows}</tbody></table></div>`;
  } else if (rows.length) {
    tableHtml = `<pre class="code-box">${esc(JSON.stringify(rows, null, 2))}</pre>`;
  }

  el.innerHTML = `<div class="res-head">${statusChip}${sqlLine}</div>${tableHtml}`;
}
