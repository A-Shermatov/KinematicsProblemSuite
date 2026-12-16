import { act, render, screen } from "@testing-library/react";
import { afterEach, describe, expect, it } from "vitest";
import { reportApiNetworkError, reportApiResponse, resetConnectionForTests } from "@kps/shared";
import { ConnectionBanner } from "./ConnectionBanner";

function setOnline(value: boolean) {
  Object.defineProperty(navigator, "onLine", { configurable: true, get: () => value });
  window.dispatchEvent(new Event(value ? "online" : "offline"));
}

afterEach(() => {
  setOnline(true);
  resetConnectionForTests();
});

describe("ConnectionBanner", () => {
  it("при связи ничего не показывает", () => {
    const { container } = render(<ConnectionBanner />);
    expect(container).toBeEmptyDOMElement();
  });

  it("без интернета говорит, что открытые задачи доступны", () => {
    render(<ConnectionBanner />);
    act(() => setOnline(false));
    expect(screen.getByRole("status")).toHaveTextContent("Нет связи с интернетом");
    act(() => setOnline(true));
    expect(screen.queryByRole("status")).toBeNull();
  });

  it("если ответ пришёл из сохранённых — предупреждает, а свежий ответ убирает полосу", () => {
    render(<ConnectionBanner />);
    act(() => reportApiResponse(true));
    expect(screen.getByRole("status")).toHaveTextContent("сохранено на телефоне");
    act(() => reportApiResponse(false));
    expect(screen.queryByRole("status")).toBeNull();
    act(() => reportApiNetworkError());
    expect(screen.getByRole("status")).toBeInTheDocument();
  });
});
