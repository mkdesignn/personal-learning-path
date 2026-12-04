defmodule LearningPathWeb.ErrorHTMLTest do
  use LearningPathWeb.ConnCase, async: true

  import Phoenix.Template, only: [render_to_string: 4]

  test "404 has its own page" do
    html = render_to_string(LearningPathWeb.ErrorHTML, "404", "html", [])
    doc = LazyHTML.from_document(html)

    assert doc |> LazyHTML.query(~s(#error-page[data-status="404"] h1)) |> LazyHTML.text() ==
             "Page not found"

    assert doc |> LazyHTML.query(~s(a[href="/profiles"])) |> Enum.count() == 1
  end

  test "500 has its own page" do
    html = render_to_string(LearningPathWeb.ErrorHTML, "500", "html", [])

    assert html |> LazyHTML.from_document() |> LazyHTML.query("#error-page h1") |> LazyHTML.text() ==
             "Something went wrong"
  end

  test "other statuses get the status text" do
    assert render_to_string(LearningPathWeb.ErrorHTML, "403", "html", []) == "Forbidden"
  end
end
