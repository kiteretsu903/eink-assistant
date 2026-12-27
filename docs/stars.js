fetch("https://api.github.com/repos/kiteretsu903/eink-assistant", { referrerPolicy: "no-referrer" })
  .then(response => response.ok ? response.json() : null)
  .then(repo => {
    if (Number.isInteger(repo?.stargazers_count)) {
      document.querySelector(".star-count").textContent =
        repo.stargazers_count.toLocaleString(document.documentElement.lang);
    }
  })
  .catch(() => { /* The repository link works without a count. */ });
