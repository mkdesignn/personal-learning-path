defmodule LearningPathWeb.SkillSearch do
  @moduledoc """
  Words the skill search matches on, besides a skill's own name.

  People write the same skill in many ways: `k8s` for Kubernetes, `postgres`
  for PostgreSQL. Spelling differences like `vue.js`, `Vue JS` or `vue3` need
  no alias here, because `assets/js/skill_picker.js` drops punctuation,
  spaces and version numbers before it compares.
  """

  @aliases %{
    ".NET" => ["dotnet", "net framework"],
    ".NET Core" => ["dotnet core", "asp.net core", "aspnet"],
    "AI" => ["artificial intelligence"],
    "AI Engineering" => ["ai engineer", "llm"],
    "AWS" => ["amazon web services", "amazon"],
    "AWS Lambda" => ["lambda", "serverless"],
    "AWS S3" => ["s3", "object storage"],
    "Agile" => ["kanban"],
    "Automation Testing" => ["test automation", "e2e", "end to end"],
    "Azure" => ["microsoft azure"],
    "Azure DevOps" => ["ado", "azure pipelines"],
    "Bash" => ["shell", "zsh", "scripting"],
    "C#" => ["csharp", "c sharp"],
    "C++" => ["cpp", "cplusplus"],
    "CSS" => ["styles", "stylesheet"],
    "Claude Code" => ["claude", "anthropic"],
    "Data Analytics" => ["analytics", "data analysis"],
    "Data Engineering" => ["etl", "data pipelines"],
    "Design" => ["ui", "ux"],
    "DevOps" => ["ci/cd", "cicd"],
    "Docker" => ["containers"],
    "Git" => ["version control"],
    "GitHub Actions" => ["gh actions"],
    "GitHub Copilot" => ["copilot"],
    "Golang" => ["go"],
    "Google Cloud" => ["gcp"],
    "HTML" => ["markup"],
    "JWT" => ["json web token"],
    "JavaScript" => ["js", "ecmascript", "es6"],
    "Kotlin" => ["kt"],
    "Kubernetes" => ["k8s", "kube"],
    "Linux" => ["unix"],
    "MS 365" => ["microsoft 365", "office 365", "o365", "office"],
    "MSSQL" => ["sql server", "microsoft sql server", "t-sql", "database"],
    "Machine Learning" => ["ml"],
    "Microsoft Power BI" => ["power bi"],
    "Microsoft Power Platform" => ["power apps", "power automate"],
    "Mobile" => ["app development"],
    "MongoDB" => ["mongo", "database"],
    "MySQL" => ["database"],
    "NoSQL" => ["database", "document database"],
    "OpenAI API" => ["openai", "gpt", "chatgpt"],
    "Oracle" => ["database"],
    "PostgreSQL" => ["postgres", "psql", "pg", "database"],
    "Project Management" => ["pm"],
    "Prompt Engineering" => ["prompting", "prompts"],
    "Python" => ["py"],
    "QA" => ["quality assurance", "testing"],
    "RAG" => ["retrieval augmented generation"],
    "REST API" => ["rest", "restful"],
    "RabbitMQ" => ["rabbit", "amqp", "message queue"],
    "React Native" => ["rn"],
    "Redis" => ["cache", "database"],
    "SQL" => ["database", "queries"],
    "SQLite" => ["database"],
    "Spring Boot" => ["spring"],
    "Terraform" => ["iac", "infrastructure as code"],
    "TypeScript" => ["ts"],
    "iOS" => ["swift", "iphone", "apple"]
  }

  @doc "The skill's name followed by its aliases, for the card's `data-terms`."
  @spec terms(String.t()) :: [String.t()]
  def terms(name), do: [name | Map.get(@aliases, name, [])]

  @doc false
  def aliased_names, do: Map.keys(@aliases)
end
