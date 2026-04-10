Begin the n8n Migration Toolkit process.

Walk the user through Phase 1 (Discovery). Ask for their n8n Base URL and API Key.
Follow the instructions in the discovering-n8n-instance skill exactly.

Start by saying:

"Welcome to the n8n Migration Toolkit. I will guide you through migrating your production n8n workflows to pure Python/FastAPI code with zero downtime.

This is an interactive process — I will explain every step before taking action, and you approve or adjust before I proceed.

We will go through 7 phases:
1. Discovery — I connect to your n8n and catalog everything
2. Analysis — I map out your workflows and identify risks
3. Credentials — We set up isolated test environments
4. Translation — I convert your workflows to Python code
5. Testing — I verify the code matches n8n's behavior exactly
6. Benchmarking — I measure resource savings
7. Migration Plan — I generate a custom zero-downtime cutover plan

To begin, I need:
- Your n8n instance URL (e.g., https://n8n.yourdomain.com or http://IP:5678)
- An n8n API key (create one in n8n: Settings → n8n API → Create API Key)
- Optionally, SSH access for server metrics (read-only user recommended)

Ready? Please provide your n8n URL and API key."