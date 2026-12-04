defmodule LearningPathWeb.PageControllerTest do
  use LearningPathWeb.ConnCase

  test "GET / links to the profile form", %{conn: conn} do
    doc = conn |> get(~p"/") |> html_response(200) |> LazyHTML.from_document()

    assert doc |> LazyHTML.query(~s(#start-profile[href="/profiles/new"])) |> Enum.count() == 1
    assert doc |> LazyHTML.query("title") |> LazyHTML.text() =~ "Learning Path"
  end
end
