(() => {
    if (!('serviceWorker' in navigator)) return;

    navigator.serviceWorker.ready.then((registration) => {
        let button;
        function showUpdate() {
            if (!navigator.serviceWorker.controller || !registration.waiting || button) return;
            button = document.createElement('button');
            button.textContent = 'Installer la mise à jour';
            button.style.cssText = 'position:fixed;top:max(8px,env(safe-area-inset-top));right:8px;z-index:20;padding:8px 12px;background:#282021;color:white;border:1px solid #fff8;border-radius:6px;';
            button.onclick = () => registration.waiting?.postMessage('update');
            document.body.append(button);
        }
        function watch(worker) {
            worker?.addEventListener('statechange', showUpdate);
        }
        registration.addEventListener('updatefound', () => watch(registration.installing));
        watch(registration.installing);
        showUpdate();
        function checkUpdate() {
            if (document.visibilityState === 'visible' && navigator.onLine) {
                registration.update().catch(() => {});
            }
        }
        document.addEventListener('visibilitychange', checkUpdate);
        window.addEventListener('online', checkUpdate);
        checkUpdate();
    });
})();
