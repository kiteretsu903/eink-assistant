const windowsDialog = document.querySelector("#windows-download-dialog");
if (typeof windowsDialog.showModal === "function") {
  document.querySelectorAll('.platform-download[aria-haspopup="dialog"]').forEach(link => {
    link.addEventListener("click", event => {
      if (event.metaKey || event.ctrlKey || event.shiftKey || event.altKey) return;
      event.preventDefault();
      windowsDialog.showModal();
    });
  });
  windowsDialog.querySelector("[data-dialog-close]").addEventListener("click", () => windowsDialog.close());
  windowsDialog.addEventListener("click", event => {
    if (event.target === windowsDialog) windowsDialog.close();
  });
}
