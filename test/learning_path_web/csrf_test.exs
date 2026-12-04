defmodule LearningPathWeb.CSRFTest do
  use LearningPathWeb.ConnCase, async: true

  # ConnTest skips the CSRF check; these tests turn it back on.
  defp checked(conn), do: Plug.Conn.put_private(conn, :plug_skip_csrf_protection, false)

  setup do
    {:ok, express} = LearningPath.Skills.find_skill_by_name("Express.js")

    {:ok, profile} =
      LearningPath.Profiles.create_profile(profile_attrs(%{"goal_skill_ids" => [express.id]}))

    %{profile: profile}
  end

  test "a stale form goes back to its page with a message, not an error", %{
    conn: conn,
    profile: profile
  } do
    conn =
      conn
      |> checked()
      |> put_req_header("referer", "http://www.example.com/profiles/#{profile.id}?changed=1")
      |> post(~p"/profiles/#{profile}/gaps", %{"skill_id" => "1", "_csrf_token" => "stale"})

    assert redirected_to(conn) == "/profiles/#{profile.id}?changed=1"
    assert Phoenix.Flash.get(conn.assigns.flash, :error) =~ "This page had expired"
    # Nothing was changed.
    assert LearningPath.Profiles.get_profile!(profile.id).goal_skill_ids == profile.goal_skill_ids
  end

  test "a referer from another site is not followed", %{conn: conn, profile: profile} do
    conn =
      conn
      |> checked()
      |> put_req_header("referer", "https://evil.example.org/phish")
      |> post(~p"/profiles/#{profile}/gaps", %{"skill_id" => "1", "_csrf_token" => "stale"})

    assert redirected_to(conn) == "/"
  end
end
