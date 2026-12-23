import { Controller } from '@hotwired/stimulus'
import { Loader } from "@googlemaps/js-api-loader";
import accessibleAutocomplete from "accessible-autocomplete";

export default class extends Controller {
  #autocompleteSuggestion = null;
  #sessionToken = null;

  static targets = [
    "nonJsInput",
    "autocompleteWrapper",
    "autocompleteInputLabel",
    "wrapper",
    "locationFormGroup",
  ];

  static values = {
    apiKey: String,
    error: String,
  };

  async connect() {
    this.#setWrapperVisibility(false);

    this.#initialiseAutoComplete();
    this.#removeNonJsInput();
    this.#showAutoCompleteLabel();
    this.#showErrorMessage();

    this.#setWrapperVisibility(true);
    await this.#initialiseService();
  }

  #showErrorMessage() {
    if (this.errorValue === "") return;

    this.locationFormGroupTarget.classList.add("govuk-form-group--error");

    const errorMessage = document.createElement("p");
    errorMessage.textContent = this.errorValue;
    errorMessage.classList.add("govuk-error-message");

    const hiddenErrorMessage = document.createElement("span");
    hiddenErrorMessage.textContent = "Error:";
    hiddenErrorMessage.classList.add("govuk-visually-hidden");
    errorMessage.prepend(hiddenErrorMessage);

    this.locationFormGroupTarget.insertBefore(
      errorMessage,
      document.getElementById(this.autocompleteWrapperTarget.id)
    );
  }

  #findPredictions = async (query, populateResults) => {
    if (!this.#autocompleteSuggestion) return;

    try {
      const { suggestions } =
        await this.#autocompleteSuggestion.fetchAutocompleteSuggestions({
          input: query,
          sessionToken: this.#sessionToken,
          includedRegionCodes: ["gb"],
        });

      populateResults(this.#formatSuggestions(suggestions));
    } catch (error) {
      populateResults([]);
    }
  };

  #formatSuggestions(suggestions) {
    if (!suggestions) return [];

    return suggestions
      .filter((suggestion) => suggestion.placePrediction)
      .map((suggestion) =>
        suggestion.placePrediction.text.toString().replace(", UK", "")
      );
  }

  #removeNonJsInput() {
    // This input is needed to support users who have JavaScript turned off.
    document
      .getElementById(this.nonJsInputTarget.id)
      .closest(".govuk-form-group")
      .remove();
  }

  async #initialiseService() {
    const loader = new Loader({
      apiKey: this.apiKeyValue,
    });

    const { AutocompleteSuggestion, AutocompleteSessionToken } =
      await loader.importLibrary("places");

    this.#sessionToken = new AutocompleteSessionToken();
    this.#autocompleteSuggestion = AutocompleteSuggestion;
  }

  #initialiseAutoComplete() {
    accessibleAutocomplete({
      element: document.getElementById("location-autocomplete"),
      id: this.nonJsInputTarget.id,
      name: this.nonJsInputTarget.name,
      source: this.#findPredictions,
      autoselect: true,
      displayMenu: "overlay",
      defaultValue: this.nonJsInputTarget.value,
    });
  }

  #showAutoCompleteLabel() {
    this.autocompleteInputLabelTarget.classList.remove("govuk-visually-hidden");
  }

  #setWrapperVisibility(visible) {
    // To reduce any shift as the page loads, hide the section on initialisation (which
    // maintains the space), then show it when loaded.
    this.wrapperTarget.style.visibility = visible ? "" : "hidden";
  }
}
