# home-energy-infra

Skupna infrastruktura projekta home-energy: vse, kar teče v gruči, a ne pripada
nobeni storitvi. Zaenkrat je to NATS z JetStreamom.

## NATS

Mapa `nats/` je Helm chart, ki:

- namesti uradni [NATS chart](https://github.com/nats-io/k8s/tree/main/helm/charts/nats)
  z vklopljenim JetStreamom in trajnim diskom,
- po vsaki namestitvi z Jobom ustvari ali posodobi streame
  (skripta `nats/files/create-streams.sh`).

| stream | subjecti | hramba |
| --- | --- | --- |
| `TELEMETRY` | `telemetry.>` | 7 dni, največ 512 MB |
| `DEVICE_EVENTS` | `device.>` | 30 dni, največ 128 MB |
| `DLQ` | `dlq.>` | 30 dni, največ 128 MB |

Vsi streami zavržejo sporočilo z enakim `Nats-Msg-Id`, ki pride v 2 minutah.
Oblika sporočil je opisana v
[pogodbe.md](https://github.com/rso-project-team04/project-docs/blob/main/docs/pogodbe.md).

Storitve v istem imenskem prostoru se povežejo na `nats://nats:4222`.

## Lokalni zagon

Potrebuješ `docker`, [`kind`](https://kind.sigs.k8s.io/), `kubectl` in [`helm`](https://helm.sh/).

```bash
kind create cluster --name energija
helm repo add nats https://nats-io.github.io/k8s/helm/charts/
helm dependency build nats
helm upgrade --install nats nats --namespace dev --create-namespace --wait
```

Preverjanje:

```bash
kubectl -n dev logs job/nats-streams
kubectl -n dev exec deploy/nats-box -- nats stream ls
```

Za storitev, ki teče na tvojem računalniku (npr. iz IDE-ja):

```bash
kubectl -n dev port-forward svc/nats 4222:4222
# storitev uporabi NATS_URL=nats://localhost:4222
```

## Okolji

| okolje | kje | ukaz |
| --- | --- | --- |
| dev | lokalno (kind) | `helm upgrade --install nats nats -f nats/values-dev.yaml -n dev` |
| staging | AKS | `helm upgrade --install nats nats -f nats/values-staging.yaml -n staging` |
| prod | AKS | `helm upgrade --install nats nats -f nats/values-prod.yaml -n prod` |

NATS teče v vsakem imenskem prostoru posebej, skupaj s storitvami tistega okolja.

## Sprememba streama

Popravi vrstico v `nats/files/create-streams.sh` in poženi `helm upgrade --install …`.
Job stream posodobi; vrste shranjevanja (disk/pomnilnik) ni mogoče spremeniti.

## Omejitve

NATS teče kot en strežnik, streami imajo eno repliko. Ob izpadu poda so
sporočila na disku varna, a NATS je do ponovnega zagona nedosegljiv.
Za visoko razpoložljivost bi potrebovali tri strežnike in tri replike,
kar presega kredit Azure for Students.
