# Changing the model

Every agent in this library ships on **OpenAI gpt-5.4**. That is the model it was tested on. The model is your choice, and you can change it per agent after you import a team.

1. In AI Designer, add the provider you want under **System Options** with its key, if it isn't there yet.
2. Go to **Profiles**, open the agent's profile, set the provider and model, and save.
3. Ask the agent a question that needs a tool, and check that it calls the tool rather than offering to.
