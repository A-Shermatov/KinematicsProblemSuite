import { StrictMode } from "react";
import { createRoot } from "react-dom/client";
import "katex/dist/katex.min.css";
import "./index.css";
import { App } from "./App";
import { listenForInstallPrompt } from "./pwa/install";
import { registerServiceWorker } from "./pwa/register";

const root = document.getElementById("root");
if (!root) throw new Error("#root not found");

createRoot(root).render(
  <StrictMode>
    <App />
  </StrictMode>,
);

listenForInstallPrompt();
registerServiceWorker();
