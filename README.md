# 🔐 SecureFlow — Pipeline DevSecOps de ponta a ponta

[![devsecops](https://github.com/Ds411225/secureflow-devsecops/actions/workflows/devsecops.yml/badge.svg)](https://github.com/Ds411225/secureflow-devsecops/actions/workflows/devsecops.yml)

**Pipeline de referência que leva um serviço do commit ao cluster com segurança em cada etapa:** segredos, SAST, dependências, IaC, imagem de container, SBOM, assinatura com Sigstore/Cosign, proveniência SLSA, policy-as-code (OPA + Kyverno) e DAST com OWASP ZAP.

![Pipeline do SecureFlow](docs/pipeline.png)

---

## 🎯 O problema

Segurança que fica só no fim do processo chega tarde e custa caro. O SecureFlow aplica o *shift-left*: cada commit passa por portões automáticos e **nada chega ao Kubernetes sem estar escaneado, assinado e de acordo com as políticas**. No cluster, o Kyverno recusa qualquer imagem que não tenha sido assinada por este pipeline.

## 🏗️ Fluxo

```
 git push / PR
     │
     ├─► 🔑 Gitleaks ........ segredos em todo o histórico do Git
     ├─► 🧠 Semgrep ......... SAST (Python, Dockerfile, security-audit) → SARIF no GitHub Security
     ├─► 🧪 Ruff + Pytest ... lint e testes com cobertura mínima de 85%
     ├─► 📦 pip-audit ....... SCA: CVEs nas dependências Python
     └─► 📜 Trivy config + Conftest (OPA) + Kyverno CLI ... IaC e policy-as-code
                    │  (todos precisam passar)
                    ▼
     🐳 Build da imagem (multi-stage, non-root, patch do SO)
     ├─► 🔍 Trivy image ..... bloqueia CVEs HIGH/CRITICAL com correção disponível
     ├─► 📋 Syft ............ SBOM CycloneDX
     ├─► ✍️  Cosign keyless .. assinatura (Fulcio + Rekor) + attestation do SBOM
     └─► 🧾 SLSA provenance . attestation de build no GHCR
                    ▼
     🕷️ OWASP ZAP baseline .. DAST contra o container em execução
                    ▼
     🚀 Argo CD (GitOps) ──► Kubernetes ──► Kyverno verifica assinatura e políticas na admissão
```

| Etapa | Ferramenta | Falha o pipeline quando… |
|---|---|---|
| Segredos | Gitleaks | encontra credencial em qualquer commit |
| SAST | Semgrep | encontra padrão inseguro no código ou no Dockerfile |
| SCA | pip-audit | existe CVE conhecida numa dependência |
| IaC | Trivy config | Dockerfile/manifests com falha HIGH/CRITICAL |
| Policy-as-code | Conftest (OPA/Rego) + Kyverno CLI | manifest roda como root, privilegiado, sem limites, com `:latest` ou registry não confiável |
| Imagem | Trivy image | CVE HIGH/CRITICAL corrigível |
| Supply chain | Syft + Cosign + SLSA | — (gera SBOM, assina e registra proveniência) |
| DAST | OWASP ZAP | alerta de segurança na API em execução |
| Admissão | Kyverno | imagem sem assinatura válida deste workflow |

## 🧱 Hardening aplicado

- **Container:** build multi-stage, usuário sem privilégios (UID 10001), `apt-get upgrade` na base, sem docs da API em produção, sem header `server`, `HEALTHCHECK`.
- **Kubernetes:** namespace com Pod Security `restricted`, `runAsNonRoot`, `readOnlyRootFilesystem`, `drop: ALL`, `seccompProfile: RuntimeDefault`, sem token de ServiceAccount montado, limites de CPU e memória, probes e NetworkPolicy *default deny*.
- **API:** validação de entrada com Pydantic e cabeçalhos de segurança (CSP, X-Frame-Options, nosniff, Referrer-Policy…).
- **Exceções controladas:** o `.trivyignore` só aceita entradas com justificativa e data de expiração, e o pipeline comprova a mitigação (ex.: `setuptools` removido da imagem).
- **Testes de política:** um manifest propositalmente inseguro (`policy/conftest/tests/bad-deployment.yaml`) **precisa ser recusado** pelo OPA e pelo Kyverno; se passar, o CI falha.

## 📁 Estrutura

```
app/                      API FastAPI (workload de exemplo)
tests/                    testes unitários
Dockerfile                imagem hardened
k8s/                      manifests (Kustomize) com hardening
policy/conftest/          políticas OPA/Rego + manifest inseguro de teste
policy/kyverno/           ClusterPolicies (pod security + verificação de assinatura) e testes
deploy/argocd/            Application do Argo CD (GitOps)
.github/workflows/        pipeline devsecops.yml
.zap/                     regras do OWASP ZAP
```

## ▶️ Rodando localmente

```bash
make test            # lint + testes
make docker          # build da imagem
make run             # sobe a API em http://localhost:8080
make policy          # Conftest + Kyverno contra os manifests (requer Docker)
```

Verificar a assinatura de uma imagem publicada:

```bash
cosign verify ghcr.io/ds411225/secureflow-api:0.1.0 \
  --certificate-identity "https://github.com/Ds411225/secureflow-devsecops/.github/workflows/devsecops.yml@refs/heads/main" \
  --certificate-oidc-issuer https://token.actions.githubusercontent.com
```

## 🗺️ Próximos passos

- [ ] Deploy em cluster (AKS/EKS) com Argo CD e Kyverno em modo *Enforce*
- [ ] Gate de *policy exceptions* com aprovação via PR
- [ ] Dashboard de vulnerabilidades (DefectDojo) consolidando SARIF/SBOM
- [ ] Migrar as políticas Kyverno para `ValidatingPolicy`/`ImageValidatingPolicy` (CEL, Kyverno 1.20+)
- [ ] Renovate para atualização automática de dependências

## 👤 Autor

**Dionatan da Silva Mello** — DevOps / SRE / DevSecOps
[LinkedIn](https://www.linkedin.com/in/dionatan-smello-217575383/) · [GitHub](https://github.com/Ds411225)

Licença MIT.
