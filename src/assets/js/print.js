if (new URLSearchParams(location.search).has('print-pdf')) {
  const style = document.getElementById('print-style');
  style.href = new URL('pdf.css', style.href);
}
