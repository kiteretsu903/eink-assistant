(() => {
  let returnFocus = null;

  function dialogFor(platform) {
    return document.querySelector(`#${platform}-download-dialog`);
  }

  document.querySelectorAll("[data-download-platform]").forEach((trigger) => {
    trigger.addEventListener("click", (event) => {
      const dialog = dialogFor(trigger.dataset.downloadPlatform);
      if (!dialog || typeof dialog.showModal !== "function") return;
      event.preventDefault();
      returnFocus = trigger;
      dialog.showModal();
      dialog.querySelector("[data-dialog-close]")?.focus();
    });
  });

  document.querySelectorAll(".download-dialog").forEach((dialog) => {
    dialog.querySelector("[data-dialog-close]")?.addEventListener("click", () => dialog.close());
    dialog.addEventListener("click", (event) => {
      if (event.target === dialog) dialog.close();
    });
    dialog.addEventListener("close", () => {
      returnFocus?.focus();
      returnFocus = null;
    });
  });
})();
