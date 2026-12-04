defmodule LearningPathWeb.GapControllerTest do
  use LearningPathWeb.ConnCase, async: true

  alias LearningPath.Paths
  alias LearningPath.Profiles
  alias LearningPath.Skills

  defp id(name), do: elem(Skills.find_skill_by_name(name), 1).id

  defp doc(conn), do: conn |> html_response(200) |> LazyHTML.from_document()

  setup do
    {:ok, profile} =
      Profiles.create_profile(profile_attrs(%{"goal_skill_ids" => [id("Express.js")]}))

    %{profile: profile}
  end

  test "the profile page offers to add and remove gaps", %{conn: conn, profile: profile} do
    doc = conn |> get(~p"/profiles/#{profile}") |> doc()

    # A skill needed on the way can be marked as known.
    assert doc |> LazyHTML.query("#remove-gap-#{id("Node.js")}") |> LazyHTML.text() =~
             "I know this already"

    # The only goal can't be removed.
    assert doc |> LazyHTML.query("#remove-gap-#{id("Express.js")}") |> Enum.count() == 0
    # Skills already on the line are not offered again.
    assert doc
           |> LazyHTML.query(
             ~s(#add-gap-skill button[name="skill_id"][value="#{id("Kubernetes")}"])
           )
           |> Enum.count() == 1

    assert doc
           |> LazyHTML.query(~s(#add-gap-skill button[name="skill_id"][value="#{id("Node.js")}"]))
           |> Enum.count() == 0
  end

  test "adding a skill puts it on the line", %{conn: conn, profile: profile} do
    conn = post(conn, ~p"/profiles/#{profile}/gaps", skill_id: "#{id("TypeScript")}")

    assert redirected_to(conn) == ~p"/profiles/#{profile}?changed=1"
    assert Phoenix.Flash.get(conn.assigns.flash, :info) == "TypeScript added to your goals."

    doc = conn |> recycle() |> get(~p"/profiles/#{profile}") |> doc()

    assert doc |> LazyHTML.query("#remove-gap-#{id("TypeScript")}") |> LazyHTML.text() =~
             "Remove goal"
  end

  test "with a path, the message says how the path changed", %{conn: conn, profile: profile} do
    {:ok, path} = Paths.create_path(profile)
    {:ok, _} = Paths.set_step_done(path, hd(path.steps).id, true)

    conn = post(conn, ~p"/profiles/#{profile}/gaps", skill_id: "#{id("TypeScript")}")

    assert Phoenix.Flash.get(conn.assigns.flash, :info) ==
             "TypeScript added to your goals. Your path changed. Added TypeScript. 1 done step kept."

    doc = conn |> recycle() |> get(~p"/profiles/#{profile}/path") |> doc()
    assert doc |> LazyHTML.query("#path-changes") |> LazyHTML.text() =~ "Added TypeScript."
    assert doc |> LazyHTML.query(~s([data-step][data-status="done"])) |> Enum.count() == 1
  end

  test "removing a skill needed on the way moves it to known skills", %{
    conn: conn,
    profile: profile
  } do
    {:ok, _path} = Paths.create_path(profile)

    conn = delete(conn, ~p"/profiles/#{profile}/gaps/#{id("Node.js")}")

    assert Phoenix.Flash.get(conn.assigns.flash, :info) ==
             "Node.js moved to the skills you know. Your path changed. Removed JavaScript and Node.js. Up next is now Express.js."

    assert id("Node.js") in Profiles.get_profile!(profile.id).known_skill_ids
  end

  test "an older profile without a goal or experience can still change its gaps", %{conn: conn} do
    # Saved before experience and the goal were asked for.
    profile =
      LearningPath.Repo.insert!(%LearningPath.Profiles.Profile{
        name: "Old",
        goal_skill_ids: [id("Express.js")]
      })

    conn = post(conn, ~p"/profiles/#{profile}/gaps", skill_id: "#{id("TypeScript")}")
    assert Phoenix.Flash.get(conn.assigns.flash, :info) == "TypeScript added to your goals."

    conn = conn |> recycle() |> delete(~p"/profiles/#{profile}/gaps/#{id("Node.js")}")
    assert Phoenix.Flash.get(conn.assigns.flash, :info) =~ "Node.js moved to the skills you know."
  end

  test "a skill you know can't be added, and the message says why", %{conn: conn} do
    {:ok, profile} =
      Profiles.create_profile(
        profile_attrs(%{"known_skill_ids" => [id("PHP")], "goal_skill_ids" => [id("Express.js")]})
      )

    conn = post(conn, ~p"/profiles/#{profile}/gaps", skill_id: "#{id("PHP")}")

    assert Phoenix.Flash.get(conn.assigns.flash, :error) ==
             "It could not be added: you already know PHP."
  end

  test "removing the last goal is refused", %{conn: conn, profile: profile} do
    conn = delete(conn, ~p"/profiles/#{profile}/gaps/#{id("Express.js")}")
    assert Phoenix.Flash.get(conn.assigns.flash, :error) =~ "Keep at least one goal"
  end

  test "bad input is refused", %{conn: conn, profile: profile} do
    conn = post(conn, ~p"/profiles/#{profile}/gaps", skill_id: "nope")
    assert Phoenix.Flash.get(conn.assigns.flash, :error) == "Pick a skill to add."

    conn = conn |> recycle() |> delete(~p"/profiles/#{profile}/gaps/#{id("Kubernetes")}")
    assert Phoenix.Flash.get(conn.assigns.flash, :error) == "That skill is not one of your gaps."
  end
end
