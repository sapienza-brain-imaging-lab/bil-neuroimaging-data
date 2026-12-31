function require (name, toolbox)
	%REQUIRE Give an error when a function or class of another toolbox is missing
	%
	%  ni.internal.require("ni.render.Rendering", "BIL Neuroimaging UI Toolbox")

	arguments
		name(1,1)		string
		toolbox(1,1)	string
	end

	if isempty(which(name))
		throwAsCaller(MException('ni:missingToolbox', 'This function requires the %s.', toolbox));
	end
end
