# Yamada Hello World

```sh
cd examples/hello_world
shards install
crystal run src/main.cr
```

Server defaults to `http://127.0.0.1:3000`. Override with `HOST` and `PORT`.

```sh
curl http://127.0.0.1:3000/
curl http://127.0.0.1:3000/hello/Ada
curl 'http://127.0.0.1:3000/search?q=Crystal'
curl -H 'Content-Type: application/json' \
  -d '{"message":"Hi"}' http://127.0.0.1:3000/echo
```
