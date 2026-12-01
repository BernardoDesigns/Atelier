// Save keeps the page's switches and fields as they were last saved. It says "Saved" when something
// changed and "Nothing to save" when nothing did.
(function () {
  var saved = {};
  var tracked = document.querySelectorAll('[data-track]');
  function read(el) { return el.type === 'checkbox' ? String(el.checked) : el.value; }
  tracked.forEach(function (el, i) { saved[i] = read(el); });
  var save = document.querySelector('[data-save]');
  var status = document.querySelector('.status');
  if (save && status) {
    save.addEventListener('click', function () {
      var dirty = false;
      tracked.forEach(function (el, i) { if (read(el) !== saved[i]) { dirty = true; saved[i] = read(el); } });
      status.textContent = dirty ? 'Saved' : 'Nothing to save';
    });
  }
  document.querySelectorAll('[data-checkin]').forEach(function (b) {
    b.addEventListener('click', function () {
      var row = b.closest('tr');
      row.querySelector('.state').textContent = 'In';
      b.disabled = true;
    });
  });
})();
