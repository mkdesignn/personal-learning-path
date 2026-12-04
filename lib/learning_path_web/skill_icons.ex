defmodule LearningPathWeb.SkillIcons do
  @moduledoc """
  Picks an icon for each skill in the graph, by skill name.

  Tools and languages use their logo from Devicon (MIT license), stored in
  `priv/static/images/skills/`. Ideas without a logo, like Agile or RAG, use a
  hero icon. A skill missing from the map gets a generic icon, so a new skill
  in the graph never breaks a page.
  """

  @logos %{
    ".NET" => "dot-net",
    ".NET Core" => "dotnetcore",
    "AWS" => "amazonwebservices",
    "Android" => "android",
    "Angular" => "angular",
    "Azure" => "azure",
    "Azure DevOps" => "azuredevops",
    "Bash" => "bash",
    "Bootstrap" => "bootstrap",
    "C#" => "csharp",
    "C++" => "cplusplus",
    "CSS" => "css3",
    "Claude Code" => "claudecode",
    "Cypress" => "cypressio",
    "Dart" => "dart",
    "Django" => "django",
    "Docker" => "docker",
    "Express.js" => "express",
    "FastAPI" => "fastapi",
    "Figma" => "figma",
    "Firebase" => "firebase",
    "Flask" => "flask",
    "Flutter" => "flutter",
    "Git" => "git",
    "GitHub Actions" => "githubactions",
    "GitHub Copilot" => "githubcopilot",
    "GitLab" => "gitlab",
    "Golang" => "go",
    "Google Cloud" => "googlecloud",
    "Grafana" => "grafana",
    "GraphQL" => "graphql",
    "HTML" => "html5",
    "JSON" => "json",
    "JWT" => "jwt",
    "Java" => "java",
    "JavaScript" => "javascript",
    "Jenkins" => "jenkins",
    "Jest" => "jest",
    "Jira" => "jira",
    "Kotlin" => "kotlin",
    "Kubernetes" => "kubernetes",
    "Laravel" => "laravel",
    "Linux" => "linux",
    "MSSQL" => "microsoftsqlserver",
    "MongoDB" => "mongodb",
    "MySQL" => "mysql",
    "Nest.js" => "nestjs",
    "Next.js" => "nextjs",
    "Node.js" => "nodejs",
    "NumPy" => "numpy",
    "Oracle" => "oracle",
    "PHP" => "php",
    "Pandas" => "pandas",
    "Playwright" => "playwright",
    "PostgreSQL" => "postgresql",
    "Postman" => "postman",
    "Python" => "python",
    "RabbitMQ" => "rabbitmq",
    "React Native" => "reactnative",
    "React.js" => "react",
    "Redis" => "redis",
    "SQLite" => "sqlite",
    "Selenium" => "selenium",
    "Spring Boot" => "spring",
    "Tailwind" => "tailwindcss",
    "Terraform" => "terraform",
    "TypeScript" => "typescript",
    "Vite" => "vitejs",
    "Vue.js" => "vuejs",
    "WordPress" => "wordpress",
    "iOS" => "apple",
    "jQuery" => "jquery"
  }

  @hero_icons %{
    "AI" => "hero-sparkles",
    "AI Engineering" => "hero-wrench-screwdriver",
    "API" => "hero-code-bracket-square",
    "AWS Lambda" => "hero-bolt",
    "AWS S3" => "hero-archive-box",
    "Agile" => "hero-arrow-path",
    "Automation Testing" => "hero-play",
    "Data Analytics" => "hero-chart-bar",
    "Data Engineering" => "hero-circle-stack",
    "Design" => "hero-swatch",
    "DevOps" => "hero-arrow-path-rounded-square",
    "LangChain" => "hero-link",
    "MS 365" => "hero-squares-2x2",
    "Machine Learning" => "hero-cpu-chip",
    "Microservices" => "hero-cube-transparent",
    "Microsoft Power BI" => "hero-presentation-chart-bar",
    "Microsoft Power Platform" => "hero-squares-plus",
    "Mobile" => "hero-device-phone-mobile",
    "NoSQL" => "hero-circle-stack",
    "OpenAI API" => "hero-chat-bubble-oval-left-ellipsis",
    "Project Management" => "hero-clipboard-document-list",
    "Prompt Engineering" => "hero-chat-bubble-left-right",
    "QA" => "hero-check-badge",
    "RAG" => "hero-document-magnifying-glass",
    "REST API" => "hero-server-stack",
    "SQL" => "hero-table-cells",
    "Scrum" => "hero-users",
    "Tableau" => "hero-chart-pie"
  }

  @type icon :: {:logo, String.t()} | {:hero, String.t()}

  @doc "The icon for a skill name: `{:logo, file_name}` or `{:hero, icon_name}`."
  @spec for_name(String.t()) :: icon()
  def for_name(name) do
    case Map.fetch(@logos, name) do
      {:ok, slug} -> {:logo, slug <> ".svg"}
      :error -> {:hero, Map.get(@hero_icons, name, "hero-academic-cap")}
    end
  end

  @doc false
  def logo_slugs, do: Map.values(@logos)
end
