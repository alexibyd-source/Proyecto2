(() => {
  let stripeScript;

  function loadStripe() {
    if (!stripeScript) {
      stripeScript = new Promise((resolve, reject) => {
        const script = document.createElement('script');
        script.src = 'https://js.stripe.com/endive/stripe.js';
        script.onload = resolve;
        script.onerror = () => {
          script.remove();
          reject(new Error('Stripe.js failed to load'));
        };
        document.head.append(script);
      }).catch((error) => {
        stripeScript = undefined;
        throw error;
      });
    }
    return stripeScript;
  }

  window.mountStripeDemo = (host, key, clientSecret, onHeight, onComplete, onError) => {
    const container = document.createElement('div');
    host.append(container);
    let checkout;
    let stopped = false;
    let started = false;
    const observer = new ResizeObserver(async () => {
      if (stopped || !host.isConnected) return;
      const height = container.offsetHeight;
      if (height > 0) onHeight(height);
      if (started) return;
      started = true;
      try {
        await loadStripe();
        if (stopped) return;
        const stripe = window.Stripe(key, { locale: 'es' });
        checkout = await stripe.createEmbeddedCheckoutPage({
          fetchClientSecret: async () => clientSecret,
          onComplete: () => { if (!stopped) onComplete(); },
        });
        if (stopped) {
          checkout.destroy();
          return;
        }
        checkout.mount(container);
      } catch {
        if (!stopped) onError();
      }
    });
    observer.observe(container);
    return () => {
      stopped = true;
      observer.disconnect();
      checkout?.destroy();
    };
  };
})();
