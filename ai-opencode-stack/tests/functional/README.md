Run from the stack directory with a Docker daemon and Compose plugin:

```bash
export STACK_ROOT="$(pwd)"
docker compose -f tests/functional/compose-functional.test.yaml up --abort-on-container-exit --exit-code-from tester-service
```

The test uses the `litellm-functional` Compose project, its own database and volumes, fake credentials, and the test configuration in this directory. It mounts the Docker socket in the tester container, which grants the tester control of the Docker daemon. Do not override the project name or point this test at a production configuration. The test creates sensitive-format backup files containing only test data under `tests/functional/backups`.

To remove the test containers and volumes after inspecting results:

```bash
docker compose -f tests/functional/compose-functional.test.yaml down -v
```

Use a fresh test project for each run; the database test table already exists after a successful run.
