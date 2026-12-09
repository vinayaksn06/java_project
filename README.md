# Good Goods Shopping Cart

A self-contained, static shopping-cart demo built with HTML, CSS, and vanilla JavaScript.

## Files

- `index.html` — the complete application. Styles, scripts, product data, and UI are included inline.

There are no build steps, package installs, or external assets required. Deploy the project folder as a static site, with `index.html` at the site root.

## Deploy

- **Netlify:** Drag the project folder into Netlify Drop, or connect its Git repository. No build command is needed; use the project root as the publish directory.
- **Vercel:** Import the repository and select the Other framework preset. Leave the build command empty and set the output directory to `.`.
- **GitHub Pages:** Push the project to a repository, then enable Pages in the repository settings and publish from the branch and root folder containing `index.html`.

## Demo limitations

Checkout only displays an order summary; it does not collect shipping details, process payments, or create a real order. Cart contents are saved in the current browser using local storage. Product prices, tax, shipping, and promo codes are demo values. Connect a backend and payment provider before accepting real orders.
