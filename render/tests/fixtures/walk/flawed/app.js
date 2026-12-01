// Save always says what the page now holds. On a page with overdue alert switches the confirmation names
// the channels that are on, so "Saved. Overdue alerts: email only." is only true when text messages are off.
(function () {
  var save = document.querySelector('[data-save]');
  var status = document.querySelector('.status');
  if (save && status) {
    save.addEventListener('click', function () {
      var overdue = document.querySelectorAll('[data-overdue]');
      if (!overdue.length) {
        status.textContent = 'Saved.';
        return;
      }
      var on = [];
      overdue.forEach(function (el) {
        if (el.checked) on.push(el.getAttribute('data-overdue') === 'text' ? 'text messages' : 'email');
      });
      var said = on.length === 0 ? 'none' : on.length === 2 ? on[0] + ' and ' + on[1] : on[0] + ' only';
      status.textContent = 'Saved. Overdue alerts: ' + said + '.';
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
