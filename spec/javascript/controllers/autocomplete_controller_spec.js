import { Application } from '@hotwired/stimulus'
import AutocompleteController from "autocomplete_controller.js";

describe("AutocompleteController", () => {
  const fetchSuggestions = jest.fn();

  beforeAll(() => {
    const application = Application.start();
    application.register("autocomplete", AutocompleteController);
  });

  beforeEach(() => {
    clearHead();
    setupGoogleMock();
  });

  describe("connecting", () => {
    beforeEach(() => {
      setBody();
    });

    it("shows the section (after hiding it, to reduce content shift)", () => {
      const wrapper = document.getElementsByTagName("form")[0];

      expect(wrapper.style.visibility).toEqual("");
    });

    it("removes the non-JavaScript input", () => {
      expect(
        document.querySelector('[data-autocomplete-target="nonJsInput"]')
      ).toBeFalsy();
    });

    it("shows the autocomplete label", () => {
      expect(
        document.querySelector(
          '[data-autocomplete-target="autocompleteInputLabel"]'
        ).classList
      ).not.toContain("govuk-visually-hidden");
    });
  });

  describe("suggestions", () => {
    const search = async (query) => {
      const input = document.querySelector("input.autocomplete__input");
      input.value = query;
      input.dispatchEvent(new Event("input", { bubbles: true }));
      await new Promise((resolve) => setTimeout(resolve, 50));
      return Array.from(document.querySelectorAll("li.autocomplete__option")).map(
        (li) => li.textContent.trim()
      );
    };

    beforeEach(() => {
      setBody();
    });

    it("shows formatted suggestions", async () => {
      fetchSuggestions.mockResolvedValue({
        suggestions: [
          { placePrediction: { text: { toString: () => "Leeds, UK" } } },
        ],
      });

      expect(await search("Lee")).toEqual(["Leeds"]);
      expect(fetchSuggestions).toHaveBeenCalledWith(
        expect.objectContaining({ input: "Lee", includedRegionCodes: ["gb"] })
      );
    });

    it("shows no suggestions when the request fails", async () => {
      fetchSuggestions.mockRejectedValue(new Error("fail"));

      expect(await search("Lee")).toEqual([]);
    });
  });

  describe("errors", () => {
    beforeEach(() => {
      setBody(true);
    });

    it("shows an GOV.UK error message", () => {
      const locationFormGroup = document.querySelector(
        '[data-autocomplete-target="locationFormGroup"]'
      );

      expect(locationFormGroup.classList).toContain("govuk-form-group--error");

      const errorMessage = locationFormGroup.getElementsByTagName("p")[0];
      const hiddenErrorMessage = errorMessage.getElementsByTagName("span")[0];

      expect(errorMessage.textContent).toEqual(
        "Error:Must be at least 2 characters"
      );
      expect(errorMessage.classList).toContain("govuk-error-message");
      expect(hiddenErrorMessage.classList).toContain("govuk-visually-hidden");
    });
  });

  const setBody = (errors = false) => {
    document.body.innerHTML = `
      <form class="school-search-form" id="new_" novalidate="novalidate" data-controller="autocomplete" data-autocomplete-target="wrapper" data-autocomplete-api-key-value="KEY" action="/candidates/schools" accept-charset="UTF-8" method="get">
        <div class="govuk-form-group">
          <label for="location-field" class="govuk-label">Enter location or postcode</label>
          <input id="location-field" class="govuk-input" required="required" minlength="2" type="search" data-autocomplete-target="nonJsInput" name="location">
        </div>

        <div class="govuk-form-group" data-autocomplete-target="locationFormGroup">
          <label for="location-autocomplete" data-autocomplete-target="autocompleteInputLabel" class="govuk-label govuk-visually-hidden">Enter location or postcode</label>
          <div id="location-autocomplete" data-autocomplete-target="autocompleteWrapper" class="govuk-body"></div>
        </div>

        <div class="school-search-form__submit">
          <div class="govuk-form-group">
            <button type="submit" formnovalidate="formnovalidate" class="govuk-button" data-module="govuk-button" data-prevent-double-click="true" aria-label="Search for schools offering school experience">Search</button>
          </div>
        </div>
      </form>
    `;

    if (errors) {
      const form = document.body.getElementsByTagName("form")[0];
      form.setAttribute(
        "data-autocomplete-error-value",
        "Must be at least 2 characters"
      );
    }
  };

  const setupGoogleMock = () => {
    const places = {
      AutocompleteSuggestion: {
        fetchAutocompleteSuggestions: fetchSuggestions,
      },
      AutocompleteSessionToken: jest.fn(),
    };

    global.window.google = {
      maps: {
        importLibrary: jest.fn().mockResolvedValue(places),
      },
    };
  };

  const clearHead = () => {
    document.head.innerHTML = null;
  };
});
